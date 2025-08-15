# ChronoVault - Decentralized Temporal Storage Platform

A Clarity smart contract for the Stacks blockchain that enables users to create time-locked digital vaults containing messages, media, or audio recordings that can only be accessed after a specified delay period.

## Overview

ChronoVault allows users to create digital temporal vaults that remain sealed until a predetermined block height is reached. These vaults can contain various types of content (text, media, audio) and can be made public or private with specific designated users.

## Features

- **Time-Locked Content**: Vaults are secured until a specified block height
- **Multiple Content Types**: Support for text, media, and audio recordings
- **Privacy Controls**: Create private vaults for specific designated users or public ones
- **Social Interactions**: Approve and report vaults once they're available
- **User Statistics**: Track creation, access, and approval activities
- **Random Discovery**: Find random available vaults from the archive

## Core Functions

### Creating Vaults

```clarity
(create-vault content-hash title description vault-format unlock-delay is-private designated-user categories)
```

Creates a new temporal vault with the following parameters:
- `content-hash`: Hash of the vault content (max 256 chars)
- `title`: Brief title/subject line (max 64 chars)
- `description`: Detailed description (max 256 chars)
- `vault-format`: Content type ("text", "media", or "audio")
- `unlock-delay`: Blocks until unlock (1-52560 blocks)
- `is-private`: Boolean for privacy setting
- `designated-user`: Optional specific designated user
- `categories`: Up to 5 tags for categorization

### Accessing Vaults

```clarity
(access-vault vault-id)
```

Accesses an available vault. Only works if:
- The unlock block height has been reached
- The vault hasn't been accessed yet
- The caller is authorized (for private vaults)

### Social Features

```clarity
(approve-vault vault-id)  ; Like/upvote a vault
(report-vault vault-id)   ; Report inappropriate content
``` line (max 64 chars)
- `note`: Detailed description (max 256 chars)
- `capsule-format`: Content type ("message", "image", or "voice")
- `release-delay`: Blocks until release (1-52560 blocks)
- `is-private`: Boolean for privacy setting
- `receiver`: Optional specific recipient
- `labels`: Up to 5 tags for categorization

### Retrieving Capsules

```clarity
(retrieve-capsule capsule-id)
```

Retrieves an available capsule. Only works if:
- The release block height has been reached
- The capsule hasn't been retrieved yet
- The caller is authorized (for private capsules)

### Social Features

```clarity
(endorse-capsule capsule-id)  ; Like/upvote a capsule
(flag-capsule capsule-id)     ; Report inappropriate content
```

## Read-Only Functions

- `get-vault-details`: View vault information (if available)
- `get-user-stats`: View user activity statistics
- `get-total-vaults`: Get total number of vaults created
- `is-vault-approved-by-user`: Check if user approved a vault

## Error Handling

The contract includes comprehensive error handling with specific error codes:
- `err-not-available (u102)`: Vault not yet unlocked
- `err-already-accessed (u101)`: Vault already accessed
- `err-invalid-vault (u103)`: Vault doesn't exist
- `err-vault-removed (u109)`: Vault has been deleted
- Plus validation errors for input parameters

## Data Structures

### Vault Structure
```clarity
{
  creator: principal,
  content-hash: string-ascii,
  unlock-height: uint,
  is-private: bool,
  is-accessed: bool,
  is-removed: bool,
  designated-user: optional principal,
  approvals: uint,
  violations: uint,
  vault-format: string-ascii
}
```

### Vault Metadata
```clarity
{
  title: string-ascii,
  description: string-ascii,
  creation-height: uint,
  modification-height: uint,
  categories: list of strings
}
```

## Usage Examples

### Create a Public Text Vault
```clarity
(create-vault 
  "hash123..." 
  "Future Message" 
  "A message from 2024" 
  "text" 
  u144    ; ~1 day delay
  false   ; public
  none    ; no specific designated user
  (list "greeting" "time" "message"))
```

### Create a Private Media Vault
```clarity
(create-vault 
  "mediahash456..." 
  "Wedding Photo" 
  "Our special day" 
  "media" 
  u1008   ; ~1 week delay
  true    ; private
  (some 'SP1ABC...)  ; specific designated user
  (list "wedding" "photo" "personal"))
```

## Security Features

- **Admin Controls**: System admin can pause contract and remove inappropriate content
- **Content Moderation**: Users can report inappropriate vaults
- **Access Control**: Private vaults restricted to intended designated users
- **Input Validation**: Comprehensive parameter sanitization

## Technical Details

- **Blockchain**: Stacks
- **Language**: Clarity
- **Max Unlock Delay**: 52,560 blocks (~1 year assuming 10-minute blocks)
- **Storage**: On-chain metadata, content referenced by hash
- **Gas Optimization**: Efficient data structures and validation

## Development

The contract is designed for deployment on the Stacks blockchain and follows Clarity best practices for security, efficiency, and maintainability.
