;; title: ProxyChain
;; version: 1.0.0
;; summary: Digital proxy system with permissioned delegation and vote escrow mechanics
;; description: Manages proxy delegation for annual meeting participation with vote locking

;; traits
;;

;; token definitions
;;

;; constants
;;

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ALREADY-DELEGATED (err u101))
(define-constant ERR-NO-DELEGATION (err u102))
(define-constant ERR-MEETING-NOT-FOUND (err u103))
(define-constant ERR-MEETING-ENDED (err u104))
(define-constant ERR-MEETING-NOT-STARTED (err u105))
(define-constant ERR-ALREADY-VOTED (err u106))
(define-constant ERR-INVALID-VOTE-POWER (err u107))
(define-constant ERR-LOCK-PERIOD-ACTIVE (err u108))
(define-constant ERR-INVALID-MEETING-TIME (err u109))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; data vars
;;

;; Track total meetings created
(define-data-var meeting-nonce uint u0)

;; data maps
;;

;; Proxy delegation map: principal -> proxy address
(define-map delegations
    principal
    {
        proxy: principal,
        delegated-at: uint,
        lock-until: uint,
        vote-power: uint
    }
)

;; Reverse lookup: proxy -> list of delegators
(define-map proxy-delegators
    principal
    (list 100 principal)
)

;; Meeting data
(define-map meetings
    uint
    {
        title: (string-ascii 100),
        description: (string-ascii 500),
        start-time: uint,
        end-time: uint,
        creator: principal,
        total-votes: uint,
        active: bool
    }
)

;; Voting records: meeting-id + voter -> vote data
(define-map votes
    {meeting-id: uint, voter: principal}
    {
        vote-power: uint,
        voted-at: uint,
        vote-choice: (string-ascii 50)
    }
)

;; Vote escrow: track locked voting power
(define-map vote-escrow
    principal
    {
        locked-amount: uint,
        unlock-time: uint
    }
)

;; public functions
;;

;; Delegate voting rights to a proxy
(define-public (delegate-to-proxy (proxy principal) (lock-blocks uint) (vote-power uint))
    (let
        (
            (delegator tx-sender)
            (unlock-time (+ stacks-block-height lock-blocks))
        )
        ;; Validation
        (asserts! (> vote-power u0) ERR-INVALID-VOTE-POWER)
        (asserts! (is-none (map-get? delegations delegator)) ERR-ALREADY-DELEGATED)

        ;; Store delegation
        (map-set delegations
            delegator
            {
                proxy: proxy,
                delegated-at: stacks-block-height,
                lock-until: unlock-time,
                vote-power: vote-power
            }
        )

        ;; Add delegator to proxy's list
        (map-set proxy-delegators
            proxy
            (unwrap! (as-max-len?
                (append (default-to (list) (map-get? proxy-delegators proxy)) delegator)
                u100)
                ERR-NOT-AUTHORIZED
            )
        )

        ;; Lock vote power in escrow
        (map-set vote-escrow
            delegator
            {
                locked-amount: vote-power,
                unlock-time: unlock-time
            }
        )

        (ok true)
    )
)

;; Revoke delegation
(define-public (revoke-delegation)
    (let
        (
            (delegator tx-sender)
            (delegation-data (unwrap! (map-get? delegations delegator) ERR-NO-DELEGATION))
        )
        ;; Check if lock period has passed
        (asserts! (>= stacks-block-height (get lock-until delegation-data)) ERR-LOCK-PERIOD-ACTIVE)

        ;; Remove delegation
        (map-delete delegations delegator)

        ;; Remove from vote escrow
        (map-delete vote-escrow delegator)

        (ok true)
    )
)

;; Create a new meeting
(define-public (create-meeting (title (string-ascii 100)) (description (string-ascii 500)) (start-time uint) (end-time uint))
    (let
        (
            (meeting-id (+ (var-get meeting-nonce) u1))
        )
        ;; Validation
        (asserts! (> end-time start-time) ERR-INVALID-MEETING-TIME)
        (asserts! (> start-time stacks-block-height) ERR-INVALID-MEETING-TIME)

        ;; Create meeting
        (map-set meetings
            meeting-id
            {
                title: title,
                description: description,
                start-time: start-time,
                end-time: end-time,
                creator: tx-sender,
                total-votes: u0,
                active: true
            }
        )

        ;; Increment nonce
        (var-set meeting-nonce meeting-id)

        (ok meeting-id)
    )
)

;; Vote in a meeting (can be called by delegator or their proxy)
(define-public (vote-in-meeting (meeting-id uint) (vote-choice (string-ascii 50)))
    (let
        (
            (voter tx-sender)
            (meeting-data (unwrap! (map-get? meetings meeting-id) ERR-MEETING-NOT-FOUND))
            (delegation-data (map-get? delegations voter))
        )
        ;; Validate meeting is active and within timeframe
        (asserts! (get active meeting-data) ERR-MEETING-ENDED)
        (asserts! (>= stacks-block-height (get start-time meeting-data)) ERR-MEETING-NOT-STARTED)
        (asserts! (<= stacks-block-height (get end-time meeting-data)) ERR-MEETING-ENDED)

        ;; Check if already voted
        (asserts! (is-none (map-get? votes {meeting-id: meeting-id, voter: voter})) ERR-ALREADY-VOTED)

        ;; Determine vote power (if delegated, use delegated power)
        (let
            (
                (vote-power (if (is-some delegation-data)
                    (get vote-power (unwrap-panic delegation-data))
                    u1
                ))
            )
            ;; Record vote
            (map-set votes
                {meeting-id: meeting-id, voter: voter}
                {
                    vote-power: vote-power,
                    voted-at: stacks-block-height,
                    vote-choice: vote-choice
                }
            )

            ;; Update meeting total votes
            (map-set meetings
                meeting-id
                (merge meeting-data {total-votes: (+ (get total-votes meeting-data) vote-power)})
            )

            (ok true)
        )
    )
)

;; Vote as a proxy on behalf of delegators
(define-public (proxy-vote (meeting-id uint) (vote-choice (string-ascii 50)))
    (let
        (
            (proxy tx-sender)
            (meeting-data (unwrap! (map-get? meetings meeting-id) ERR-MEETING-NOT-FOUND))
            (delegators (default-to (list) (map-get? proxy-delegators proxy)))
        )
        ;; Validate meeting is active and within timeframe
        (asserts! (get active meeting-data) ERR-MEETING-ENDED)
        (asserts! (>= stacks-block-height (get start-time meeting-data)) ERR-MEETING-NOT-STARTED)
        (asserts! (<= stacks-block-height (get end-time meeting-data)) ERR-MEETING-ENDED)

        ;; Process votes for all delegators
        (ok (fold process-delegator-vote delegators {meeting-id: meeting-id, vote-choice: vote-choice, total-power: u0}))
    )
)

;; Close a meeting (only creator can close)
(define-public (close-meeting (meeting-id uint))
    (let
        (
            (meeting-data (unwrap! (map-get? meetings meeting-id) ERR-MEETING-NOT-FOUND))
        )
        ;; Only creator can close
        (asserts! (is-eq tx-sender (get creator meeting-data)) ERR-NOT-AUTHORIZED)

        ;; Mark as inactive
        (map-set meetings
            meeting-id
            (merge meeting-data {active: false})
        )

        (ok true)
    )
)

;; read only functions
;;

;; Get delegation info for a principal
(define-read-only (get-delegation (delegator principal))
    (map-get? delegations delegator)
)

;; Get delegators for a proxy
(define-read-only (get-proxy-delegators (proxy principal))
    (map-get? proxy-delegators proxy)
)

;; Get meeting information
(define-read-only (get-meeting (meeting-id uint))
    (map-get? meetings meeting-id)
)

;; Get vote information
(define-read-only (get-vote (meeting-id uint) (voter principal))
    (map-get? votes {meeting-id: meeting-id, voter: voter})
)

;; Get vote escrow information
(define-read-only (get-vote-escrow (user principal))
    (map-get? vote-escrow user)
)

;; Get total vote power for a proxy
(define-read-only (get-proxy-vote-power (proxy principal))
    (let
        (
            (delegators (default-to (list) (map-get? proxy-delegators proxy)))
        )
        (ok (fold sum-vote-power delegators u0))
    )
)

;; Check if user can vote (either directly or as proxy)
(define-read-only (can-vote (user principal) (meeting-id uint))
    (let
        (
            (meeting-data (map-get? meetings meeting-id))
        )
        (match meeting-data
            meeting
            (and
                (get active meeting)
                (>= stacks-block-height (get start-time meeting))
                (<= stacks-block-height (get end-time meeting))
                (is-none (map-get? votes {meeting-id: meeting-id, voter: user}))
            )
            false
        )
    )
)

;; private functions
;;

;; Helper function to process delegator vote
(define-private (process-delegator-vote (delegator principal) (context {meeting-id: uint, vote-choice: (string-ascii 50), total-power: uint}))
    (let
        (
            (delegation-data (map-get? delegations delegator))
            (meeting-id (get meeting-id context))
            (vote-choice (get vote-choice context))
        )
        (match delegation-data
            delegation
            (if (and
                    (is-eq (get proxy delegation) tx-sender)
                    (is-none (map-get? votes {meeting-id: meeting-id, voter: delegator}))
                )
                ;; Record vote for this delegator
                (begin
                    (map-set votes
                        {meeting-id: meeting-id, voter: delegator}
                        {
                            vote-power: (get vote-power delegation),
                            voted-at: stacks-block-height,
                            vote-choice: vote-choice
                        }
                    )
                    {
                        meeting-id: meeting-id,
                        vote-choice: vote-choice,
                        total-power: (+ (get total-power context) (get vote-power delegation))
                    }
                )
                context
            )
            context
        )
    )
)

;; Helper function to sum vote power
(define-private (sum-vote-power (delegator principal) (sum uint))
    (let
        (
            (delegation-data (map-get? delegations delegator))
        )
        (match delegation-data
            delegation
            (+ sum (get vote-power delegation))
            sum
        )
    )
)
