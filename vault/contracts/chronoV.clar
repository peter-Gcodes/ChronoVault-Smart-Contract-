;; ChronoVault - Decentralized Temporal Storage Platform
;; Written in Clarity for Stacks blockchain

;; Error codes
(define-constant err-admin-only (err u100))
(define-constant err-already-accessed (err u101))
(define-constant err-not-available (err u102))
(define-constant err-invalid-vault (err u103))
(define-constant err-vault-secured (err u104))
(define-constant err-invalid-unlock-delay (err u105))
(define-constant err-invalid-title-length (err u106))
(define-constant err-invalid-description-length (err u107))
(define-constant err-invalid-vault-format (err u108))
(define-constant err-vault-removed (err u109))
(define-constant err-self-assign (err u110))
(define-constant err-system-suspended (err u111))
(define-constant err-invalid-categories (err u112))
(define-constant err-invalid-content-hash (err u113))
(define-constant err-invalid-designated-user (err u114))
(define-constant err-invalid-privacy-flag (err u115))

;; Constants
(define-constant system-admin tx-sender)
(define-constant max-title-length u64)
(define-constant max-description-length u256)
(define-constant min-unlock-delay u1)
(define-constant max-unlock-delay u52560)
(define-constant text-format "text")
(define-constant media-format "media")
(define-constant audio-format "audio")

;; Data Variables
(define-data-var total-vaults uint u0)
(define-data-var entropy-seed uint u1)
(define-data-var system-suspended bool false)

;; Define vault structure
(define-map vaults uint {
    creator: principal,
    content-hash: (string-ascii 256),
    unlock-height: uint,
    is-private: bool,
    is-accessed: bool,
    is-removed: bool,
    designated-user: (optional principal),
    approvals: uint,
    violations: uint,
    vault-format: (string-ascii 5)
})

;; Define vault metadata
(define-map vault-details uint {
    title: (string-ascii 64),
    description: (string-ascii 256),
    creation-height: uint,
    modification-height: uint,
    categories: (list 5 (string-ascii 32))
})

;; User interaction tracking
(define-map user-metrics principal {
    vaults-created: uint,
    vaults-accessed: uint,
    approvals-given: uint
})

;; Vault approvals tracking
(define-map vault-approvals (tuple (vault-id uint) (user principal)) bool)

;; Private validation functions
(define-private (is-valid-vault-format (vault-format (string-ascii 5)))
    (and 
        (is-some (as-max-len? vault-format u5))
        (or 
            (is-eq vault-format text-format)
            (is-eq vault-format media-format)
            (is-eq vault-format audio-format)
        )))

(define-private (sanitize-content-hash (content-hash (string-ascii 256)))
    (match (as-max-len? content-hash u256)
        success (ok content-hash)
        (err err-invalid-content-hash)))

(define-private (sanitize-unlock-delay (unlock-delay uint))
    (if (and (>= unlock-delay min-unlock-delay) (<= unlock-delay max-unlock-delay))
        (ok unlock-delay)
        (err err-invalid-unlock-delay)))

(define-private (sanitize-title (title (string-ascii 64)))
    (match (as-max-len? title u64)
        success (if (<= (len title) max-title-length)
            (ok title)
            (err err-invalid-title-length))
        (err err-invalid-title-length)))

(define-private (sanitize-description (description (string-ascii 256)))
    (match (as-max-len? description u256)
        success (if (<= (len description) max-description-length)
            (ok description)
            (err err-invalid-description-length))
        (err err-invalid-description-length)))

(define-private (sanitize-categories (categories (list 5 (string-ascii 32))))
    (match (as-max-len? categories u5)
        success (ok categories)
        (err err-invalid-categories)))

(define-private (sanitize-designated-user (designated-user (optional principal)))
    (ok designated-user))

(define-private (sanitize-is-private (is-private bool))
    (if (or (is-eq is-private true) (is-eq is-private false))
        (ok is-private)
        (err err-invalid-privacy-flag)))

(define-private (validate-vault-params 
    (title (string-ascii 64))
    (description (string-ascii 256))
    (vault-format (string-ascii 5))
    (unlock-delay uint)
    (content-hash (string-ascii 256))
    (categories (list 5 (string-ascii 32))))
    (begin
        (asserts! (is-some (as-max-len? title u64)) (err err-invalid-title-length))
        (asserts! (is-some (as-max-len? description u256)) (err err-invalid-description-length))
        (asserts! (is-valid-vault-format vault-format) (err err-invalid-vault-format))
        (try! (sanitize-unlock-delay unlock-delay))
        (asserts! (is-some (as-max-len? content-hash u256)) (err err-invalid-content-hash))
        (asserts! (is-some (as-max-len? categories u5)) (err err-invalid-categories))
        (ok true)))

(define-private (update-user-stats (user principal) (action (string-ascii 6)))
    (let ((current-stats (default-to 
            { vaults-created: u0, vaults-accessed: u0, approvals-given: u0 }
            (map-get? user-metrics user))))
        (if (is-eq action "create")
            (map-set user-metrics user (merge current-stats { vaults-created: (+ (get vaults-created current-stats) u1) }))
            (if (is-eq action "claim")
                (map-set user-metrics user (merge current-stats { vaults-accessed: (+ (get vaults-accessed current-stats) u1) }))
                (if (is-eq action "like")
                    (map-set user-metrics user (merge current-stats { approvals-given: (+ (get approvals-given current-stats) u1) }))
                    false)))))

;; Public functions

;; Contract management
(define-public (toggle-system-suspension)
    (begin
        (asserts! (is-eq tx-sender system-admin) (err err-admin-only))
        (ok (var-set system-suspended (not (var-get system-suspended))))))

;; Create a new vault
(define-public (create-vault 
    (content-hash (string-ascii 256)) 
    (title (string-ascii 64))
    (description (string-ascii 256))
    (vault-format (string-ascii 5))
    (unlock-delay uint)
    (is-private bool)
    (designated-user (optional principal))
    (categories (list 5 (string-ascii 32))))
    
    (begin
        (asserts! (not (var-get system-suspended)) (err err-system-suspended))
        (try! (validate-vault-params title description vault-format unlock-delay content-hash categories))
        
        (let ((vault-id (var-get total-vaults))
              (validated-content-hash (try! (sanitize-content-hash content-hash)))
              (validated-unlock-delay (try! (sanitize-unlock-delay unlock-delay)))
              (validated-is-private (try! (sanitize-is-private is-private)))
              (validated-designated-user (sanitize-designated-user designated-user))
              (validated-title (try! (sanitize-title title)))
              (validated-description (try! (sanitize-description description)))
              (validated-categories (try! (sanitize-categories categories)))
              (unlock-height (+ block-height validated-unlock-delay)))
            
            ;; Store vault data
            (map-set vaults vault-id {
                creator: tx-sender,
                content-hash: validated-content-hash,
                unlock-height: unlock-height,
                is-private: validated-is-private,
                is-accessed: false,
                is-removed: false,
                designated-user: (unwrap! validated-designated-user (err err-invalid-designated-user)),
                approvals: u0,
                violations: u0,
                vault-format: vault-format
            })
            
            ;; Store metadata
            (map-set vault-details vault-id {
                title: validated-title,
                description: validated-description,
                creation-height: block-height,
                modification-height: block-height,
                categories: validated-categories
            })
            
            ;; Update stats
            (update-user-stats tx-sender "create")
            
            ;; Increment total vaults
            (var-set total-vaults (+ vault-id u1))
            (ok vault-id))))

;; Access a vault
(define-public (access-vault (vault-id uint))
    (let ((vault (unwrap! (map-get? vaults vault-id) (err err-invalid-vault))))
        (asserts! (not (var-get system-suspended)) (err err-system-suspended))
        (asserts! (not (get is-removed vault)) (err err-vault-removed))
        (asserts! (>= block-height (get unlock-height vault)) (err err-not-available))
        (asserts! (not (get is-accessed vault)) (err err-already-accessed))
        (asserts! (or
            (is-none (get designated-user vault))
            (is-eq (some tx-sender) (get designated-user vault)))
            (err err-admin-only))
        
        ;; Mark as accessed and update stats
        (map-set vaults vault-id (merge vault { is-accessed: true }))
        (update-user-stats tx-sender "claim")
        (ok true)))

;; Approve a vault
(define-public (approve-vault (vault-id uint))
    (let ((vault (unwrap! (map-get? vaults vault-id) (err err-invalid-vault)))
          (approval-key {vault-id: vault-id, user: tx-sender}))
        (asserts! (not (var-get system-suspended)) (err err-system-suspended))
        (asserts! (not (get is-removed vault)) (err err-vault-removed))
        (asserts! (>= block-height (get unlock-height vault)) (err err-not-available))
        (asserts! (is-none (map-get? vault-approvals approval-key)) (err err-already-accessed))
        
        ;; Update approvals count and record user interaction
        (map-set vaults vault-id (merge vault { approvals: (+ (get approvals vault) u1) }))
        (map-set vault-approvals approval-key true)
        (update-user-stats tx-sender "like")
        (ok true)))

;; Report inappropriate content
(define-public (report-vault (vault-id uint))
    (let ((vault (unwrap! (map-get? vaults vault-id) (err err-invalid-vault))))
        (asserts! (not (var-get system-suspended)) (err err-system-suspended))
        (asserts! (not (get is-removed vault)) (err err-vault-removed))
        
        ;; Increment violations count
        (map-set vaults vault-id (merge vault { violations: (+ (get violations vault) u1) }))
        (ok true)))

;; Remove vault (only creator or system admin)
(define-public (remove-vault (vault-id uint))
    (let ((vault (unwrap! (map-get? vaults vault-id) (err err-invalid-vault))))
        (asserts! (or 
            (is-eq tx-sender (get creator vault))
            (is-eq tx-sender system-admin))
            (err err-admin-only))
        
        (map-set vaults vault-id (merge vault { is-removed: true }))
        (ok true)))

;; Get a random unaccessed vault
(define-public (get-random-vault)
    (let ((current-seed (var-get entropy-seed))
          (total (var-get total-vaults)))
        
        (asserts! (not (var-get system-suspended)) (err err-system-suspended))
        
        ;; Update random seed
        (var-set entropy-seed (+ current-seed block-height))
        
        ;; Get random vault ID
        (let ((random-id (mod current-seed total)))
            (ok (unwrap! (map-get? vaults random-id) (err err-invalid-vault))))))

;; Read functions

;; Get vault details if available
(define-read-only (get-vault-details (vault-id uint))
    (let ((vault (unwrap! (map-get? vaults vault-id) (err err-invalid-vault))))
        (asserts! (not (get is-removed vault)) (err err-vault-removed))
        (if (>= block-height (get unlock-height vault))
            (ok {
                vault: vault,
                details: (unwrap! (map-get? vault-details vault-id) (err err-invalid-vault))
            })
            (err err-not-available))))

;; Get user statistics
(define-read-only (get-user-stats (user principal))
    (ok (default-to 
        { vaults-created: u0, vaults-accessed: u0, approvals-given: u0 }
        (map-get? user-metrics user))))

;; Get total number of vaults
(define-read-only (get-total-vaults)
    (ok (var-get total-vaults)))

;; Check if vault is approved by user
(define-read-only (is-vault-approved-by-user (vault-id uint) (user principal))
    (ok (is-some (map-get? vault-approvals {vault-id: vault-id, user: user}))))