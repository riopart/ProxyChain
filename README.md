# ProxyChain

Digital proxy system with permissioned delegation and vote escrow mechanics for annual meeting participation on the Stacks blockchain.

## Overview

ProxyChain is a decentralized smart contract system built with Clarity that enables secure and transparent proxy voting for organizational meetings. The contract implements delegation mechanisms with time-locked vote escrow, allowing principals to delegate their voting rights to trusted proxies while maintaining security through time-based locks and vote power tracking.

## Features

- **Proxy Delegation**: Principals can delegate their voting rights to designated proxies with customizable vote power
- **Time-Locked Escrow**: Vote delegations are locked for a specified block period to prevent manipulation
- **Meeting Management**: Create and manage meetings with defined start and end times
- **Flexible Voting**: Support for both direct voting and proxy-based voting on behalf of delegators
- **Vote Power Tracking**: Transparent tracking of vote power across delegations and meetings
- **Revocation Mechanism**: Delegators can revoke their delegation after the lock period expires
- **Meeting Controls**: Meeting creators can close meetings when voting is complete

## Technical Specifications

**Blockchain**: Stacks
**Language**: Clarity
**Version**: 1.0.0
**Contract Name**: ProxyChain

### Data Structures

#### Delegations Map
Stores delegation relationships between delegators and proxies:
- `proxy`: Principal address receiving delegation
- `delegated-at`: Block height when delegation was created
- `lock-until`: Block height when delegation can be revoked
- `vote-power`: Amount of voting power delegated

#### Meetings Map
Stores meeting information:
- `title`: Meeting title (max 100 characters)
- `description`: Meeting description (max 500 characters)
- `start-time`: Block height when meeting starts
- `end-time`: Block height when meeting ends
- `creator`: Principal who created the meeting
- `total-votes`: Accumulated vote power
- `active`: Boolean status of the meeting

#### Votes Map
Records individual votes for meetings:
- `vote-power`: Vote power used
- `voted-at`: Block height when vote was cast
- `vote-choice`: Vote selection (max 50 characters)

#### Vote Escrow Map
Tracks locked voting power:
- `locked-amount`: Amount of vote power locked
- `unlock-time`: Block height when votes unlock

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Node.js](https://nodejs.org/) (v14 or higher)
- Stacks wallet for deployment

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd ProxyChain
```

2. Navigate to the contract directory:
```bash
cd ProxyChain_contract
```

3. Install dependencies:
```bash
npm install
```

4. Run tests:
```bash
clarinet test
```

5. Check contract syntax:
```bash
clarinet check
```

## Usage Examples

### Delegating Voting Rights

Delegate your voting rights to a proxy with 1000 blocks lock period and 100 vote power:

```clarity
(contract-call? .ProxyChain delegate-to-proxy
  'ST1PROXY_ADDRESS
  u1000
  u100)
```

### Creating a Meeting

Create a new meeting with specified start and end times:

```clarity
(contract-call? .ProxyChain create-meeting
  "Annual General Meeting 2026"
  "Quarterly review and strategic planning session"
  u1000000
  u1001000)
```

### Voting in a Meeting

Cast a vote in a meeting (as delegator or proxy):

```clarity
(contract-call? .ProxyChain vote-in-meeting
  u1
  "approve")
```

### Proxy Voting on Behalf of Delegators

Proxy votes for all their delegators at once:

```clarity
(contract-call? .ProxyChain proxy-vote
  u1
  "approve")
```

### Revoking Delegation

Revoke your delegation after the lock period expires:

```clarity
(contract-call? .ProxyChain revoke-delegation)
```

### Querying Delegation Information

Check delegation status for a principal:

```clarity
(contract-call? .ProxyChain get-delegation 'ST1DELEGATOR_ADDRESS)
```

Check total vote power for a proxy:

```clarity
(contract-call? .ProxyChain get-proxy-vote-power 'ST1PROXY_ADDRESS)
```

## Contract Functions Documentation

### Public Functions

#### `delegate-to-proxy`
Delegates voting rights to a proxy with time-locked escrow.

**Parameters:**
- `proxy` (principal): Address to receive delegation
- `lock-blocks` (uint): Number of blocks to lock the delegation
- `vote-power` (uint): Amount of voting power to delegate

**Returns:** `(response bool uint)`

**Errors:**
- `ERR-INVALID-VOTE-POWER` (u107): Vote power must be greater than 0
- `ERR-ALREADY-DELEGATED` (u101): Caller has already delegated
- `ERR-NOT-AUTHORIZED` (u100): Maximum delegators limit reached

---

#### `revoke-delegation`
Revokes an existing delegation after the lock period expires.

**Parameters:** None

**Returns:** `(response bool uint)`

**Errors:**
- `ERR-NO-DELEGATION` (u102): No delegation exists
- `ERR-LOCK-PERIOD-ACTIVE` (u108): Lock period has not expired

---

#### `create-meeting`
Creates a new meeting for voting.

**Parameters:**
- `title` (string-ascii 100): Meeting title
- `description` (string-ascii 500): Meeting description
- `start-time` (uint): Block height when meeting starts
- `end-time` (uint): Block height when meeting ends

**Returns:** `(response uint uint)` - Returns meeting ID on success

**Errors:**
- `ERR-INVALID-MEETING-TIME` (u109): End time must be after start time, start time must be in future

---

#### `vote-in-meeting`
Casts a vote in an active meeting.

**Parameters:**
- `meeting-id` (uint): ID of the meeting
- `vote-choice` (string-ascii 50): Vote selection

**Returns:** `(response bool uint)`

**Errors:**
- `ERR-MEETING-NOT-FOUND` (u103): Meeting does not exist
- `ERR-MEETING-ENDED` (u104): Meeting has ended or is inactive
- `ERR-MEETING-NOT-STARTED` (u105): Meeting has not started yet
- `ERR-ALREADY-VOTED` (u106): Voter has already cast a vote

---

#### `proxy-vote`
Allows a proxy to vote on behalf of all delegators.

**Parameters:**
- `meeting-id` (uint): ID of the meeting
- `vote-choice` (string-ascii 50): Vote selection

**Returns:** `(response {meeting-id: uint, vote-choice: (string-ascii 50), total-power: uint} uint)`

**Errors:**
- `ERR-MEETING-NOT-FOUND` (u103): Meeting does not exist
- `ERR-MEETING-ENDED` (u104): Meeting has ended or is inactive
- `ERR-MEETING-NOT-STARTED` (u105): Meeting has not started yet

---

#### `close-meeting`
Closes a meeting (only callable by meeting creator).

**Parameters:**
- `meeting-id` (uint): ID of the meeting to close

**Returns:** `(response bool uint)`

**Errors:**
- `ERR-MEETING-NOT-FOUND` (u103): Meeting does not exist
- `ERR-NOT-AUTHORIZED` (u100): Caller is not the meeting creator

---

### Read-Only Functions

#### `get-delegation`
Retrieves delegation information for a principal.

**Parameters:**
- `delegator` (principal): Address to query

**Returns:** `(optional {proxy: principal, delegated-at: uint, lock-until: uint, vote-power: uint})`

---

#### `get-proxy-delegators`
Gets the list of delegators for a proxy.

**Parameters:**
- `proxy` (principal): Proxy address to query

**Returns:** `(optional (list 100 principal))`

---

#### `get-meeting`
Retrieves meeting information.

**Parameters:**
- `meeting-id` (uint): Meeting ID to query

**Returns:** `(optional {title: (string-ascii 100), description: (string-ascii 500), start-time: uint, end-time: uint, creator: principal, total-votes: uint, active: bool})`

---

#### `get-vote`
Gets vote information for a specific voter in a meeting.

**Parameters:**
- `meeting-id` (uint): Meeting ID
- `voter` (principal): Voter address

**Returns:** `(optional {vote-power: uint, voted-at: uint, vote-choice: (string-ascii 50)})`

---

#### `get-vote-escrow`
Retrieves vote escrow information for a user.

**Parameters:**
- `user` (principal): User address to query

**Returns:** `(optional {locked-amount: uint, unlock-time: uint})`

---

#### `get-proxy-vote-power`
Calculates total vote power available to a proxy.

**Parameters:**
- `proxy` (principal): Proxy address

**Returns:** `(response uint uint)` - Total vote power from all delegators

---

#### `can-vote`
Checks if a user is eligible to vote in a meeting.

**Parameters:**
- `user` (principal): User address
- `meeting-id` (uint): Meeting ID

**Returns:** `bool` - True if user can vote, false otherwise

---

## Deployment Guide

### Local Development

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy contract in console:
```clarity
(contract-call? .ProxyChain ...)
```

### Testnet Deployment

1. Configure your deployment settings in `Clarinet.toml`

2. Deploy to testnet:
```bash
clarinet deploy --testnet
```

3. Verify deployment:
```bash
clarinet contracts check
```

### Mainnet Deployment

1. Update `Clarinet.toml` for mainnet configuration

2. Ensure you have sufficient STX for deployment fees

3. Deploy to mainnet:
```bash
clarinet deploy --mainnet
```

4. Verify contract on Stacks Explorer

## Security Notes

### Security Features

- **Time-Locked Delegations**: Prevents rapid delegation changes that could be used for vote manipulation
- **Vote Power Escrow**: Locks voting power during delegation period to ensure commitment
- **Single Vote Enforcement**: Each principal can only vote once per meeting
- **Meeting Time Validation**: Ensures meetings have valid time ranges and cannot be backdated
- **Authorization Checks**: Only meeting creators can close meetings
- **Delegation Limit**: Maximum of 100 delegators per proxy to prevent resource exhaustion

### Best Practices

1. **Lock Period Selection**: Choose appropriate lock periods based on your governance needs (longer periods = more commitment)
2. **Vote Power Allocation**: Carefully consider vote power amounts to maintain fair governance
3. **Meeting Timing**: Set realistic meeting windows accounting for block time variability
4. **Proxy Trust**: Only delegate to trusted proxies as they will have control over your votes
5. **Regular Audits**: Monitor delegation and voting activity regularly
6. **Revocation Planning**: Plan delegation revocations in advance of the unlock time

### Known Limitations

- Maximum 100 delegators per proxy
- Delegations cannot be modified during lock period
- Once voted, the vote cannot be changed
- Meeting times are based on block height, not absolute time
- String lengths are limited (title: 100, description: 500, vote-choice: 50)

## Error Codes Reference

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks required authorization |
| u101 | ERR-ALREADY-DELEGATED | Principal has already delegated |
| u102 | ERR-NO-DELEGATION | No delegation exists for principal |
| u103 | ERR-MEETING-NOT-FOUND | Specified meeting does not exist |
| u104 | ERR-MEETING-ENDED | Meeting has ended or is inactive |
| u105 | ERR-MEETING-NOT-STARTED | Meeting has not started yet |
| u106 | ERR-ALREADY-VOTED | Voter has already cast a vote |
| u107 | ERR-INVALID-VOTE-POWER | Vote power must be greater than 0 |
| u108 | ERR-LOCK-PERIOD-ACTIVE | Delegation lock period is still active |
| u109 | ERR-INVALID-MEETING-TIME | Invalid meeting time configuration |

## License

This project is licensed under the terms specified in the LICENSE file.

## Contributing

Contributions are welcome. Please ensure all tests pass before submitting pull requests.

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Run tests: `clarinet test`
5. Submit a pull request

## Support

For issues, questions, or contributions, please open an issue in the repository.
