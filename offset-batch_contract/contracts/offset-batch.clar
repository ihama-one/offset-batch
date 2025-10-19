;; title: offset-batch
;; version: 1.0.0
;; summary: Carbon credit batch processing and distribution system
;; description: Manages large-scale carbon credit batches with minting, distribution, and retirement capabilities

;; traits
;;

;; token definitions
;;

;; constants
;;
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-insufficient-credits (err u104))
(define-constant err-batch-already-exists (err u105))
(define-constant err-batch-retired (err u106))
(define-constant err-invalid-status (err u107))

;; data vars
;;
(define-data-var next-batch-id uint u0)
(define-data-var total-credits-minted uint u0)
(define-data-var total-credits-retired uint u0)

;; data maps
;;

;; Batch information
(define-map batches
  { batch-id: uint }
  {
    creator: principal,
    total-credits: uint,
    available-credits: uint,
    retired-credits: uint,
    vintage-year: uint,
    project-id: (string-ascii 64),
    status: (string-ascii 20),
    created-at: uint
  }
)

;; User credit holdings per batch
(define-map user-batch-credits
  { user: principal, batch-id: uint }
  { credits: uint, retired: uint }
)

;; Batch retirement tracking
(define-map batch-retirements
  { batch-id: uint, retirement-id: uint }
  {
    user: principal,
    amount: uint,
    reason: (string-ascii 256),
    retired-at: uint
  }
)

(define-map batch-retirement-count
  { batch-id: uint }
  { count: uint }
)

;; public functions
;;

;; Create a new carbon credit batch
(define-public (create-batch (total-credits uint) (vintage-year uint) (project-id (string-ascii 64)))
  (let
    (
      (batch-id (var-get next-batch-id))
    )
    (asserts! (> total-credits u0) err-invalid-amount)
    (asserts! (is-none (map-get? batches { batch-id: batch-id })) err-batch-already-exists)

    (map-set batches
      { batch-id: batch-id }
      {
        creator: tx-sender,
        total-credits: total-credits,
        available-credits: total-credits,
        retired-credits: u0,
        vintage-year: vintage-year,
        project-id: project-id,
        status: "active",
        created-at: stacks-block-height
      }
    )

    ;; Assign all credits to creator initially
    (map-set user-batch-credits
      { user: tx-sender, batch-id: batch-id }
      { credits: total-credits, retired: u0 }
    )

    ;; Update global stats
    (var-set total-credits-minted (+ (var-get total-credits-minted) total-credits))
    (var-set next-batch-id (+ batch-id u1))

    (ok batch-id)
  )
)

;; Transfer credits from one user to another within a batch
(define-public (transfer-credits (batch-id uint) (amount uint) (recipient principal))
  (let
    (
      (sender-balance (default-to { credits: u0, retired: u0 }
        (map-get? user-batch-credits { user: tx-sender, batch-id: batch-id })))
      (recipient-balance (default-to { credits: u0, retired: u0 }
        (map-get? user-batch-credits { user: recipient, batch-id: batch-id })))
      (batch-info (unwrap! (map-get? batches { batch-id: batch-id }) err-not-found))
    )
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= (get credits sender-balance) amount) err-insufficient-credits)
    (asserts! (is-eq (get status batch-info) "active") err-invalid-status)

    ;; Update sender balance
    (map-set user-batch-credits
      { user: tx-sender, batch-id: batch-id }
      (merge sender-balance { credits: (- (get credits sender-balance) amount) })
    )

    ;; Update recipient balance
    (map-set user-batch-credits
      { user: recipient, batch-id: batch-id }
      (merge recipient-balance { credits: (+ (get credits recipient-balance) amount) })
    )

    (ok true)
  )
)

;; Retire credits (permanently remove from circulation)
(define-public (retire-credits (batch-id uint) (amount uint) (reason (string-ascii 256)))
  (let
    (
      (user-balance (unwrap! (map-get? user-batch-credits { user: tx-sender, batch-id: batch-id })
        err-insufficient-credits))
      (batch-info (unwrap! (map-get? batches { batch-id: batch-id }) err-not-found))
      (retirement-count (default-to { count: u0 }
        (map-get? batch-retirement-count { batch-id: batch-id })))
      (retirement-id (get count retirement-count))
    )
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= (get credits user-balance) amount) err-insufficient-credits)
    (asserts! (is-eq (get status batch-info) "active") err-invalid-status)

    ;; Update user balance
    (map-set user-batch-credits
      { user: tx-sender, batch-id: batch-id }
      {
        credits: (- (get credits user-balance) amount),
        retired: (+ (get retired user-balance) amount)
      }
    )

    ;; Update batch info
    (map-set batches
      { batch-id: batch-id }
      (merge batch-info {
        available-credits: (- (get available-credits batch-info) amount),
        retired-credits: (+ (get retired-credits batch-info) amount)
      })
    )

    ;; Record retirement
    (map-set batch-retirements
      { batch-id: batch-id, retirement-id: retirement-id }
      {
        user: tx-sender,
        amount: amount,
        reason: reason,
        retired-at: stacks-block-height
      }
    )

    (map-set batch-retirement-count
      { batch-id: batch-id }
      { count: (+ retirement-id u1) }
    )

    ;; Update global stats
    (var-set total-credits-retired (+ (var-get total-credits-retired) amount))

    (ok retirement-id)
  )
)

;; Distribute credits to multiple recipients in a single transaction
(define-public (batch-distribute (batch-id uint) (recipients (list 50 { recipient: principal, amount: uint })))
  (let
    (
      (batch-info (unwrap! (map-get? batches { batch-id: batch-id }) err-not-found))
    )
    (asserts! (is-eq (get status batch-info) "active") err-invalid-status)
    (asserts! (is-eq (get creator batch-info) tx-sender) err-unauthorized)

    (ok (map distribute-to-recipient
      (map add-batch-id recipients)))
  )
)

;; Close a batch (no more transfers allowed, only retirements)
(define-public (close-batch (batch-id uint))
  (let
    (
      (batch-info (unwrap! (map-get? batches { batch-id: batch-id }) err-not-found))
    )
    (asserts! (is-eq (get creator batch-info) tx-sender) err-unauthorized)
    (asserts! (is-eq (get status batch-info) "active") err-invalid-status)

    (map-set batches
      { batch-id: batch-id }
      (merge batch-info { status: "closed" })
    )

    (ok true)
  )
)

;; read only functions
;;

;; Get batch information
(define-read-only (get-batch (batch-id uint))
  (ok (map-get? batches { batch-id: batch-id }))
)

;; Get user's credits in a specific batch
(define-read-only (get-user-credits (user principal) (batch-id uint))
  (ok (map-get? user-batch-credits { user: user, batch-id: batch-id }))
)

;; Get retirement information
(define-read-only (get-retirement (batch-id uint) (retirement-id uint))
  (ok (map-get? batch-retirements { batch-id: batch-id, retirement-id: retirement-id }))
)

;; Get total number of batches created
(define-read-only (get-total-batches)
  (ok (var-get next-batch-id))
)

;; Get global statistics
(define-read-only (get-global-stats)
  (ok {
    total-batches: (var-get next-batch-id),
    total-credits-minted: (var-get total-credits-minted),
    total-credits-retired: (var-get total-credits-retired),
    total-credits-active: (- (var-get total-credits-minted) (var-get total-credits-retired))
  })
)

;; Get batch retirement count
(define-read-only (get-batch-retirement-count (batch-id uint))
  (ok (default-to { count: u0 } (map-get? batch-retirement-count { batch-id: batch-id })))
)

;; private functions
;;

;; Helper function to add batch-id to recipient tuple
(define-private (add-batch-id (recipient-info { recipient: principal, amount: uint }))
  {
    batch-id: u0,
    recipient: (get recipient recipient-info),
    amount: (get amount recipient-info)
  }
)

;; Helper function for batch distribution
(define-private (distribute-to-recipient (recipient-info { batch-id: uint, recipient: principal, amount: uint }))
  (begin
    (unwrap-panic (transfer-credits
      (get batch-id recipient-info)
      (get amount recipient-info)
      (get recipient recipient-info)))
    true
  )
)
