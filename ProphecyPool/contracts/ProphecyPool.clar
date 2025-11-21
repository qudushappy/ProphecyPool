;; ProphecyPool - A Prediction Market Smart Contract for Stacks
;; Allows users to create predictions and place bets on outcomes

;; Constants
(define-constant contract-oracle tx-sender)
(define-constant err-oracle-only (err u300))
(define-constant err-prediction-not-found (err u301))
(define-constant err-prediction-duplicate (err u302))
(define-constant err-deadline-passed (err u303))
(define-constant err-still-open (err u304))
(define-constant err-minimum-not-met (err u305))
(define-constant err-minimum-met (err u306))
(define-constant err-invalid-wager (err u307))
(define-constant err-no-wager-found (err u308))
(define-constant err-send-failed (err u309))
(define-constant err-bad-parameters (err u310))

;; Data Variables
(define-data-var prediction-index uint u0)

;; Data Maps
(define-map predictions
  uint
  {
    oracle: principal,
    question: (string-ascii 100),
    context: (string-ascii 500),
    minimum-pool: uint,
    closing-time: uint,
    total-pooled: uint,
    resolved: bool,
    open: bool
  }
)

(define-map wagers
  {prediction-id: uint, bettor: principal}
  uint
)

(define-map oracle-predictions
  principal
  (list 100 uint)
)

;; Read-Only Functions

(define-read-only (get-prediction (prediction-id uint))
  (map-get? predictions prediction-id)
)

(define-read-only (get-wager (prediction-id uint) (bettor principal))
  (default-to u0 (map-get? wagers {prediction-id: prediction-id, bettor: bettor}))
)

(define-read-only (get-oracle-predictions (oracle principal))
  (default-to (list) (map-get? oracle-predictions oracle))
)

(define-read-only (get-prediction-index)
  (var-get prediction-index)
)

(define-read-only (is-prediction-closed (prediction-id uint))
  (match (map-get? predictions prediction-id)
    prediction (>= stacks-block-height (get closing-time prediction))
    false
  )
)

(define-read-only (is-minimum-met (prediction-id uint))
  (match (map-get? predictions prediction-id)
    prediction (>= (get total-pooled prediction) (get minimum-pool prediction))
    false
  )
)

;; Public Functions

(define-public (create-prediction (question (string-ascii 100)) (context (string-ascii 500)) (minimum-pool uint) (duration uint))
  (let
    (
      (prediction-id (var-get prediction-index))
      (closing-time (+ stacks-block-height duration))
    )
    (asserts! (> minimum-pool u0) err-bad-parameters)
    (asserts! (> duration u0) err-bad-parameters)
    
    (map-set predictions
      prediction-id
      {
        oracle: tx-sender,
        question: question,
        context: context,
        minimum-pool: minimum-pool,
        closing-time: closing-time,
        total-pooled: u0,
        resolved: false,
        open: true
      }
    )
    
    (map-set oracle-predictions
      tx-sender
      (unwrap-panic (as-max-len? (append (get-oracle-predictions tx-sender) prediction-id) u100))
    )
    
    (var-set prediction-index (+ prediction-id u1))
    (ok prediction-id)
  )
)

(define-public (place-wager (prediction-id uint) (wager-amount uint))
  (let
    (
      (prediction (unwrap! (map-get? predictions prediction-id) err-prediction-not-found))
      (current-wager (get-wager prediction-id tx-sender))
    )
    (asserts! (get open prediction) err-prediction-not-found)
    (asserts! (< stacks-block-height (get closing-time prediction)) err-deadline-passed)
    (asserts! (> wager-amount u0) err-invalid-wager)
    
    (try! (stx-transfer? wager-amount tx-sender (as-contract tx-sender)))
    
    (map-set wagers
      {prediction-id: prediction-id, bettor: tx-sender}
      (+ current-wager wager-amount)
    )
    
    (map-set predictions
      prediction-id
      (merge prediction {total-pooled: (+ (get total-pooled prediction) wager-amount)})
    )
    
    (ok true)
  )
)

(define-public (collect-winnings (prediction-id uint))
  (let
    (
      (prediction (unwrap! (map-get? predictions prediction-id) err-prediction-not-found))
    )
    (asserts! (is-eq tx-sender (get oracle prediction)) err-oracle-only)
    (asserts! (get open prediction) err-prediction-not-found)
    (asserts! (>= stacks-block-height (get closing-time prediction)) err-still-open)
    (asserts! (>= (get total-pooled prediction) (get minimum-pool prediction)) err-minimum-not-met)
    (asserts! (not (get resolved prediction)) err-minimum-met)
    
    (try! (as-contract (stx-transfer? (get total-pooled prediction) tx-sender (get oracle prediction))))
    
    (map-set predictions
      prediction-id
      (merge prediction {resolved: true, open: false})
    )
    
    (ok true)
  )
)

(define-public (retrieve-wager (prediction-id uint))
  (let
    (
      (prediction (unwrap! (map-get? predictions prediction-id) err-prediction-not-found))
      (my-wager (get-wager prediction-id tx-sender))
    )
    (asserts! (get open prediction) err-prediction-not-found)
    (asserts! (>= stacks-block-height (get closing-time prediction)) err-still-open)
    (asserts! (< (get total-pooled prediction) (get minimum-pool prediction)) err-minimum-met)
    (asserts! (> my-wager u0) err-no-wager-found)
    
    (try! (as-contract (stx-transfer? my-wager tx-sender tx-sender)))
    
    (map-set wagers
      {prediction-id: prediction-id, bettor: tx-sender}
      u0
    )
    
    (map-set predictions
      prediction-id
      (merge prediction {total-pooled: (- (get total-pooled prediction) my-wager)})
    )
    
    (ok true)
  )
)

(define-public (close-prediction (prediction-id uint))
  (let
    (
      (prediction (unwrap! (map-get? predictions prediction-id) err-prediction-not-found))
    )
    (asserts! (is-eq tx-sender (get oracle prediction)) err-oracle-only)
    (asserts! (get open prediction) err-prediction-not-found)
    (asserts! (is-eq (get total-pooled prediction) u0) err-bad-parameters)
    
    (map-set predictions
      prediction-id
      (merge prediction {open: false})
    )
    
    (ok true)
  )
)