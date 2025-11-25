;; Gig Economy Coordination Platform
;; Decentralized task marketplace with escrow

(define-constant platform-owner tx-sender)
(define-constant err-owner-permission (err u600))
(define-constant err-offline (err u601))
(define-constant err-online (err u602))
(define-constant err-task-missing (err u603))
(define-constant err-funds-insufficient (err u604))
(define-constant err-worker-unauthorized (err u605))
(define-constant err-submission-invalid (err u606))
(define-constant err-description-empty (err u607))
(define-constant err-payment-zero (err u608))
(define-constant err-deadline-invalid (err u609))
(define-constant err-id-invalid (err u610))
(define-constant err-transfer-failed (err u611))
(define-constant err-poster-conflict (err u612))
(define-constant err-timeout-error (err u613))

(define-data-var platform-online bool false)
(define-data-var task-index uint u0)
(define-data-var submission-index uint u0)
(define-data-var record-index uint u0)

(define-map gig-tasks
  { task-id: uint }
  {
    description: (string-ascii 50),
    escrow-amount: uint,
    payment-per-completion: uint,
    deadline-blocks: uint,
    assigned-workers: (list 200 principal),
    task-poster: principal,
    completion-window: uint,
    posted-at: uint
  }
)

(define-map work-submissions
  { submission-id: uint }
  {
    task-id: uint,
    worker: principal,
    compensation: uint,
    approval-status: (string-ascii 20),
    submitted-at: uint
  }
)

(define-map platform-records
  { record-id: uint }
  {
    event: (string-ascii 20),
    task-id: (optional uint),
    submission-id: (optional uint),
    user: (optional principal),
    amount: (optional uint)
  }
)

(define-private (record-event (event (string-ascii 20)) (task-id (optional uint)) (submission-id (optional uint)) (user (optional principal)) (amount (optional uint)))
  (let ((record-id (+ (var-get record-index) u1)))
    (var-set record-index record-id)
    (map-set platform-records { record-id: record-id } 
      { event: event, task-id: task-id, submission-id: submission-id, user: user, amount: amount })
    record-id
  )
)

(define-public (launch-platform)
  (begin
    (asserts! (is-eq tx-sender platform-owner) err-owner-permission)
    (asserts! (not (var-get platform-online)) err-online)
    (var-set platform-online true)
    (record-event "launched" none none none none)
    (ok true)
  )
)

(define-public (post-task (description (string-ascii 50)) (payment-per-completion uint) (deadline-blocks uint) (completion-window uint))
  (begin
    (asserts! (var-get platform-online) err-offline)
    (asserts! (> (len description) u0) err-description-empty)
    (asserts! (> payment-per-completion u0) err-payment-zero)
    (asserts! (> deadline-blocks u0) err-deadline-invalid)
    (asserts! (> completion-window u0) err-timeout-error)
    (let ((task-id (+ (var-get task-index) u1)))
      (map-set gig-tasks { task-id: task-id } 
        { description: description, escrow-amount: u0, payment-per-completion: payment-per-completion, 
          deadline-blocks: deadline-blocks, assigned-workers: (list), task-poster: tx-sender, 
          completion-window: completion-window, posted-at: block-height })
      (var-set task-index task-id)
      (record-event "task-posted" (some task-id) none (some tx-sender) none)
      (ok task-id)
    )
  )
)

(define-public (fund-task (task-id uint))
  (begin
    (asserts! (var-get platform-online) err-offline)
    (asserts! (<= task-id (var-get task-index)) err-task-missing)
    (let ((task (unwrap! (map-get? gig-tasks { task-id: task-id }) err-task-missing)))
      (asserts! (is-eq (stx-transfer? (get payment-per-completion task) tx-sender (as-contract tx-sender)) (ok true)) err-funds-insufficient)
      (record-event "funded" (some task-id) none (some tx-sender) none)
      (ok true)
    )
  )
)

(define-public (assign-worker (task-id uint) (worker principal))
  (begin
    (asserts! (var-get platform-online) err-offline)
    (asserts! (<= task-id (var-get task-index)) err-task-missing)
    (let ((task (unwrap! (map-get? gig-tasks { task-id: task-id }) err-task-missing)))
      (asserts! (is-eq tx-sender (get task-poster task)) err-poster-conflict)
      (asserts! (not (is-eq worker tx-sender)) err-poster-conflict)
      (map-set gig-tasks { task-id: task-id } 
        (merge task { escrow-amount: (+ (get escrow-amount task) (get payment-per-completion task)), 
                     assigned-workers: (unwrap! (as-max-len? (append (get assigned-workers task) worker) u200) err-task-missing) }))
      (record-event "assigned" (some task-id) none (some worker) none)
      (ok true)
    )
  )
)

(define-public (submit-work (task-id uint))
  (begin
    (asserts! (var-get platform-online) err-offline)
    (asserts! (<= task-id (var-get task-index)) err-task-missing)
    (let ((task (unwrap! (map-get? gig-tasks { task-id: task-id }) err-task-missing)) 
          (submission-id (+ (var-get submission-index) u1)))
      (asserts! (is-some (index-of (get assigned-workers task) tx-sender)) err-worker-unauthorized)
      (asserts! (<= block-height (+ (get posted-at task) (get deadline-blocks task))) err-timeout-error)
      (map-set work-submissions { submission-id: submission-id } 
        { task-id: task-id, worker: tx-sender, compensation: (get payment-per-completion task), 
          approval-status: "reviewing", submitted-at: block-height })
      (var-set submission-index submission-id)
      (record-event "submitted" (some task-id) (some submission-id) (some tx-sender) (some (get payment-per-completion task)))
      (ok submission-id)
    )
  )
)

(define-public (review-submission (submission-id uint) (accept bool))
  (begin
    (asserts! (var-get platform-online) err-offline)
    (asserts! (<= submission-id (var-get submission-index)) err-submission-invalid)
    (let ((submission (unwrap! (map-get? work-submissions { submission-id: submission-id }) err-submission-invalid)) 
          (task (unwrap! (map-get? gig-tasks { task-id: (get task-id submission) }) err-task-missing)))
      (asserts! (is-eq tx-sender (get task-poster task)) err-poster-conflict)
      (asserts! (<= block-height (+ (get submitted-at submission) (get completion-window task))) err-timeout-error)
      (if accept
        (begin
          (asserts! (>= (get escrow-amount task) (get compensation submission)) err-funds-insufficient)
          (map-set gig-tasks { task-id: (get task-id submission) } 
            (merge task { escrow-amount: (- (get escrow-amount task) (get compensation submission)) }))
          (unwrap! (as-contract (stx-transfer? (get compensation submission) tx-sender (get worker submission))) err-funds-insufficient)
          (map-set work-submissions { submission-id: submission-id } (merge submission { approval-status: "accepted" }))
          (record-event "accepted" (some (get task-id submission)) (some submission-id) (some (get worker submission)) (some (get compensation submission)))
        )
        (begin
          (map-set work-submissions { submission-id: submission-id } (merge submission { approval-status: "rejected" }))
          (record-event "rejected" (some (get task-id submission)) (some submission-id) (some (get worker submission)) none)
        )
      )
      (ok true)
    )
  )
)

(define-public (change-poster (task-id uint) (new-poster principal))
  (begin
    (asserts! (var-get platform-online) err-offline)
    (asserts! (<= task-id (var-get task-index)) err-task-missing)
    (asserts! (not (is-eq new-poster tx-sender)) err-poster-conflict)
    (let ((task (unwrap! (map-get? gig-tasks { task-id: task-id }) err-task-missing)))
      (asserts! (is-eq tx-sender (get task-poster task)) err-poster-conflict)
      (map-set gig-tasks { task-id: task-id } (merge task { task-poster: new-poster }))
      (record-event "poster-changed" (some task-id) none (some new-poster) none)
      (ok true)
    )
  )
)

(define-read-only (get-task (task-id uint))
  (ok (unwrap! (map-get? gig-tasks { task-id: task-id }) err-task-missing))
)

(define-read-only (get-submission (submission-id uint))
  (ok (unwrap! (map-get? work-submissions { submission-id: submission-id }) err-submission-invalid))
)

(define-read-only (get-record (record-id uint))
  (ok (unwrap! (map-get? platform-records { record-id: record-id }) err-id-invalid))
)

(define-read-only (total-records)
  (ok (var-get record-index))
)