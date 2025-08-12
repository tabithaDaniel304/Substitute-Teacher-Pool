;; Basic Substitute Teacher Pool
;; Emergency childcare backup system with availability posting and verification

(define-constant ERR-NOT-FOUND (err u404))
(define-constant ERR-UNAUTHORIZED (err u401))
(define-constant ERR-ALREADY-EXISTS (err u409))

;; Data structures
(define-map substitutes principal {
  contact: (string-ascii 50),
  hourly-rate: uint,
  verified: bool,
  active: bool,
  created-at: uint
})

(define-map availability principal {
  date: uint,
  start-hour: uint,
  end-hour: uint,
  available: bool
})

(define-map bookings uint {
  substitute: principal,
  client: principal,
  date: uint,
  start-hour: uint,
  end-hour: uint,
  rate: uint,
  confirmed: bool
})

(define-data-var booking-counter uint u0)

;; Register as substitute
(define-public (register-substitute (contact (string-ascii 50)) (hourly-rate uint))
  (begin
    (asserts! (is-none (map-get? substitutes tx-sender)) ERR-ALREADY-EXISTS)
    (map-set substitutes tx-sender {
      contact: contact,
      hourly-rate: hourly-rate,
      verified: false,
      active: true,
      created-at: stacks-block-height
    })
    (ok true)))

;; Post availability
(define-public (post-availability (date uint) (start-hour uint) (end-hour uint))
  (begin
    (asserts! (is-some (map-get? substitutes tx-sender)) ERR-UNAUTHORIZED)
    (map-set availability tx-sender {
      date: date,
      start-hour: start-hour,
      end-hour: end-hour,
      available: true
    })
    (ok true)))

;; Book substitute
(define-public (book-substitute (substitute principal) (date uint) (start-hour uint) (end-hour uint))
  (let ((booking-id (+ (var-get booking-counter) u1))
        (sub-data (unwrap! (map-get? substitutes substitute) ERR-NOT-FOUND))
        (availability-data (map-get? availability substitute)))
    (asserts! (get active sub-data) ERR-UNAUTHORIZED)
    (var-set booking-counter booking-id)
    (map-set bookings booking-id {
      substitute: substitute,
      client: tx-sender,
      date: date,
      start-hour: start-hour,
      end-hour: end-hour,
      rate: (get hourly-rate sub-data),
      confirmed: false
    })
    (ok booking-id)))

;; Confirm booking (substitute only)
(define-public (confirm-booking (booking-id uint))
  (let ((booking (unwrap! (map-get? bookings booking-id) ERR-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get substitute booking)) ERR-UNAUTHORIZED)
    (map-set bookings booking-id (merge booking { confirmed: true }))
    (ok true)))

;; Verify substitute (contract owner only - simplified for MVP)
(define-public (verify-substitute (substitute principal))
  (let ((sub-data (unwrap! (map-get? substitutes substitute) ERR-NOT-FOUND)))
    (map-set substitutes substitute (merge sub-data { verified: true }))
    (ok true)))

;; Read-only functions
(define-read-only (get-substitute (substitute principal))
  (map-get? substitutes substitute))

(define-read-only (get-availability (substitute principal))
  (map-get? availability substitute))

(define-read-only (get-booking (booking-id uint))
  (map-get? bookings booking-id))
