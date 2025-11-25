# Gig Economy Coordination Platform

A decentralized task marketplace smart contract built on Stacks blockchain, enabling trustless gig work coordination with built-in escrow functionality.

## Overview

This smart contract creates a platform where task posters can publish gigs, assign workers, hold funds in escrow, and compensate workers upon successful completion. All transactions are recorded on-chain, ensuring transparency and trust.

## Key Features

- **Decentralized Task Management**: Post tasks with custom descriptions, payment amounts, and deadlines
- **Built-in Escrow**: Funds are held securely in the contract until work is approved
- **Worker Assignment**: Task posters can assign specific workers to tasks
- **Submission & Review**: Workers submit completed work for poster approval
- **Event Logging**: All platform activities are recorded on-chain for transparency
- **Ownership Transfer**: Task posters can transfer task ownership to others

## Contract Functions

### Platform Management

#### `launch-platform`
Activates the platform (owner-only operation).
- **Access**: Platform owner only
- **Returns**: `(ok true)` on success

### Task Operations

#### `post-task`
```clarity
(post-task (description (string-ascii 50)) 
           (payment-per-completion uint) 
           (deadline-blocks uint) 
           (completion-window uint))
```
Creates a new task on the platform.
- **Parameters**:
  - `description`: Task description (max 50 characters)
  - `payment-per-completion`: STX amount per completion
  - `deadline-blocks`: Deadline in blocks from posting
  - `completion-window`: Review window in blocks after submission
- **Returns**: Task ID

#### `fund-task`
```clarity
(fund-task (task-id uint))
```
Transfers payment for one completion to the contract escrow.
- **Parameters**: `task-id` - ID of the task to fund
- **Note**: Automatically transfers `payment-per-completion` amount from sender

#### `assign-worker`
```clarity
(assign-worker (task-id uint) (worker principal))
```
Assigns a worker to a task and adds payment to escrow.
- **Parameters**:
  - `task-id`: Task to assign
  - `worker`: Principal address of the worker
- **Access**: Task poster only
- **Note**: Automatically increments escrow by `payment-per-completion`

### Work Submission & Review

#### `submit-work`
```clarity
(submit-work (task-id uint))
```
Worker submits completed work for review.
- **Parameters**: `task-id` - Task being completed
- **Access**: Assigned workers only
- **Returns**: Submission ID
- **Deadline**: Must be within task deadline

#### `review-submission`
```clarity
(review-submission (submission-id uint) (accept bool))
```
Task poster reviews and approves/rejects submitted work.
- **Parameters**:
  - `submission-id`: ID of submission to review
  - `accept`: `true` to accept and pay, `false` to reject
- **Access**: Task poster only
- **Action**: If accepted, transfers payment from escrow to worker
- **Deadline**: Must be within completion window

### Administrative

#### `change-poster`
```clarity
(change-poster (task-id uint) (new-poster principal))
```
Transfers task ownership to a new poster.
- **Parameters**:
  - `task-id`: Task to transfer
  - `new-poster`: New owner's principal
- **Access**: Current task poster only

### Read-Only Functions

#### `get-task`
Retrieves task details by ID.

#### `get-submission`
Retrieves submission details by ID.

#### `get-record`
Retrieves platform event record by ID.

#### `total-records`
Returns total number of platform records.

## Workflow Example

1. **Platform Launch**: Owner calls `launch-platform`
2. **Post Task**: Poster creates task with `post-task`
3. **Assign Workers**: Poster assigns workers with `assign-worker` (funds escrow automatically)
4. **Complete Work**: Worker submits with `submit-work`
5. **Review**: Poster reviews with `review-submission`
6. **Payment**: If accepted, STX automatically transfers from escrow to worker

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u600 | `err-owner-permission` | Not platform owner |
| u601 | `err-offline` | Platform not active |
| u602 | `err-online` | Platform already active |
| u603 | `err-task-missing` | Task does not exist |
| u604 | `err-funds-insufficient` | Insufficient funds in escrow |
| u605 | `err-worker-unauthorized` | Worker not assigned to task |
| u606 | `err-submission-invalid` | Invalid submission |
| u607 | `err-description-empty` | Empty task description |
| u608 | `err-payment-zero` | Payment cannot be zero |
| u609 | `err-deadline-invalid` | Invalid deadline |
| u610 | `err-id-invalid` | Invalid ID |
| u611 | `err-transfer-failed` | STX transfer failed |
| u612 | `err-poster-conflict` | Poster authorization conflict |
| u613 | `err-timeout-error` | Deadline or window expired |

## Data Structures

### Gig Tasks
Stores task information including description, escrow amount, payment, deadlines, assigned workers, and poster details.

### Work Submissions
Records worker submissions with task reference, compensation amount, approval status, and timestamp.

### Platform Records
Logs all platform events with associated task IDs, submission IDs, users, and amounts for complete audit trail.

## Security Considerations

- Workers cannot be assigned to their own tasks
- Only assigned workers can submit work for a task
- Only task posters can review submissions
- Payments are held in contract escrow until approval
- All deadlines are enforced on-chain
- Maximum of 200 workers per task