;; Skill Verification and Employer Matching Smart Contract
;; Competency-Based Hiring Platform
;; SPDX-License-Identifier: MIT

;; =============================================================================
;; CONSTANTS AND ERROR CODES
;; =============================================================================

(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u400))
(define-constant ERR_ALREADY_EXISTS (err u401))
(define-constant ERR_NOT_FOUND (err u402))
(define-constant ERR_INVALID_SCORE (err u403))
(define-constant ERR_VERIFICATION_FAILED (err u404))
(define-constant ERR_INSUFFICIENT_REPUTATION (err u405))
(define-constant ERR_MATCHING_THRESHOLD_NOT_MET (err u406))
(define-constant ERR_CONTRACT_EXPIRED (err u407))
(define-constant ERR_MILESTONE_NOT_MET (err u408))
(define-constant ERR_PAYMENT_FAILED (err u409))

;; Matching and verification constants
(define-constant MIN_SKILL_SCORE u0)
(define-constant MAX_SKILL_SCORE u100)
(define-constant MIN_MATCHING_THRESHOLD u70)
(define-constant MIN_REPUTATION_SCORE u50)
(define-constant VERIFICATION_PERIOD u1440) ;; ~10 days in blocks
(define-constant CONTRACT_DURATION u4320) ;; ~30 days in blocks

;; =============================================================================
;; DATA VARIABLES
;; =============================================================================

(define-data-var skill-certification-counter uint u0)
(define-data-var matching-request-counter uint u0)
(define-data-var hiring-contract-counter uint u0)
(define-data-var verifier-counter uint u0)

;; =============================================================================
;; DATA MAPS
;; =============================================================================

;; Skill certifications and verifications
(define-map skill-certifications
    { certification-id: uint }
    {
        candidate: principal,
        skill-name: (string-ascii 50),
        proficiency-score: uint,
        verification-method: (string-ascii 100),
        certification-date: uint,
        expiry-date: (optional uint),
        verifier: principal,
        verification-proof: (string-ascii 200),
        verified: bool,
        verification-score: uint,
        endorsements: uint
    }
)

;; Candidate profiles with verified skills
(define-map candidate-profiles
    { candidate: principal }
    {
        verified-skills: (list 30 uint), ;; List of certification IDs
        overall-rating: uint,
        completed-projects: uint,
        reputation-score: uint,
        availability-status: (string-ascii 20), ;; "available", "busy", "inactive"
        preferred-work-type: (string-ascii 20), ;; "remote", "onsite", "hybrid"
        hourly-rate: (optional uint),
        location: (string-ascii 100),
        profile-completeness: uint,
        last-active: uint
    }
)

;; Employer profiles and reputation
(define-map employer-profiles
    { employer: principal }
    {
        company-name: (string-ascii 100),
        industry: (string-ascii 50),
        company-size: (string-ascii 20), ;; "startup", "small", "medium", "large", "enterprise"
        reputation-score: uint,
        successful-hires: uint,
        active-jobs: uint,
        payment-history: uint, ;; Score based on timely payments
        verification-status: bool,
        location: (string-ascii 100),
        founded-date: uint
    }
)

;; Matching requests and results
(define-map matching-requests
    { request-id: uint }
    {
        requester: principal,
        job-requirements: (list 10 (string-ascii 50)),
        minimum-scores: (list 10 uint),
        experience-level: (string-ascii 20),
        budget-range: { min: uint, max: uint },
        location-preference: (string-ascii 100),
        remote-acceptable: bool,
        urgency-level: (string-ascii 10), ;; "low", "medium", "high", "urgent"
        request-date: uint,
        status: (string-ascii 20), ;; "open", "closed", "fulfilled"
        matched-candidates: (list 20 principal)
    }
)

;; Skill verification network
(define-map skill-verifiers
    { verifier: principal }
    {
        specialty-areas: (list 10 (string-ascii 50)),
        verification-count: uint,
        accuracy-rating: uint,
        reputation-score: uint,
        active-status: bool,
        verification-fee: uint,
        response-time: uint, ;; Average response time in blocks
        certifications-provided: (list 5 (string-ascii 100))
    }
)

;; Hiring contracts and milestones
(define-map hiring-contracts
    { contract-id: uint }
    {
        employer: principal,
        candidate: principal,
        job-description: (string-ascii 500),
        agreed-rate: uint,
        contract-type: (string-ascii 20), ;; "hourly", "fixed", "milestone"
        start-date: uint,
        end-date: (optional uint),
        milestones: (list 5 { description: (string-ascii 200), amount: uint, completed: bool }),
        total-value: uint,
        escrow-amount: uint,
        status: (string-ascii 20), ;; "pending", "active", "completed", "cancelled", "disputed"
        completion-rating: (optional uint)
    }
)

;; Candidate skill endorsements
(define-map skill-endorsements
    { certification-id: uint, endorser: principal }
    {
        endorsement-type: (string-ascii 30), ;; "peer", "manager", "client", "verifier"
        endorsement-strength: uint, ;; 1-10 scale
        endorsement-date: uint,
        comments: (optional (string-ascii 200)),
        verified-collaboration: bool
    }
)

;; Matching algorithm weights
(define-map matching-weights
    { weight-type: (string-ascii 30) }
    {
        skill-match-weight: uint,
        experience-weight: uint,
        location-weight: uint,
        rate-weight: uint,
        reputation-weight: uint,
        availability-weight: uint
    }
)

;; =============================================================================
;; PUBLIC FUNCTIONS - SKILL CERTIFICATION
;; =============================================================================

;; Register a new skill certification
(define-public (register-skill-certification 
    (skill-name (string-ascii 50))
    (proficiency-score uint)
    (verification-method (string-ascii 100))
    (verification-proof (string-ascii 200))
    (verifier principal)
    (expiry-months (optional uint))
    )
    (let 
        (
            (certification-id (+ (var-get skill-certification-counter) u1))
            (expiry-date (match expiry-months
                months (some (+ block-height (* months u4320)))
                none
            ))
        )
        (asserts! (and (>= proficiency-score MIN_SKILL_SCORE) (<= proficiency-score MAX_SKILL_SCORE)) ERR_INVALID_SCORE)
        (asserts! (> (len skill-name) u0) ERR_INVALID_SCORE)
        
        ;; Create certification record
        (map-set skill-certifications
            { certification-id: certification-id }
            {
                candidate: tx-sender,
                skill-name: skill-name,
                proficiency-score: proficiency-score,
                verification-method: verification-method,
                certification-date: block-height,
                expiry-date: expiry-date,
                verifier: verifier,
                verification-proof: verification-proof,
                verified: false,
                verification-score: u0,
                endorsements: u0
            }
        )
        
        ;; Update counter
        (var-set skill-certification-counter certification-id)
        
        ;; Update candidate profile
        (let ((current-profile (default-to 
            {
                verified-skills: (list),
                overall-rating: u0,
                completed-projects: u0,
                reputation-score: u75, ;; Starting reputation
                availability-status: "available",
                preferred-work-type: "remote",
                hourly-rate: none,
                location: "",
                profile-completeness: u20,
                last-active: block-height
            }
            (map-get? candidate-profiles { candidate: tx-sender })
        )))
            (map-set candidate-profiles
                { candidate: tx-sender }
                (merge current-profile 
                    {
                        verified-skills: (unwrap! (as-max-len? (append (get verified-skills current-profile) certification-id) u30) ERR_INVALID_SCORE),
                        profile-completeness: (if (> (+ (get profile-completeness current-profile) u15) u100) u100 (+ (get profile-completeness current-profile) u15)),
                        last-active: block-height
                    }
                )
            )
        )
        
        (ok certification-id)
    )
)

;; Verify a skill certification
(define-public (verify-skill-certification (certification-id uint) (verification-score uint) (verified bool))
    (let ((certification (unwrap! (map-get? skill-certifications { certification-id: certification-id }) ERR_NOT_FOUND)))
        (asserts! (is-eq tx-sender (get verifier certification)) ERR_NOT_AUTHORIZED)
        (asserts! (not (get verified certification)) ERR_ALREADY_EXISTS)
        (asserts! (and (>= verification-score MIN_SKILL_SCORE) (<= verification-score MAX_SKILL_SCORE)) ERR_INVALID_SCORE)
        
        ;; Update certification with verification
        (map-set skill-certifications
            { certification-id: certification-id }
            (merge certification 
                {
                    verified: verified,
                    verification-score: verification-score
                }
            )
        )
        
        ;; Update verifier statistics
        (let ((verifier-profile (default-to 
            {
                specialty-areas: (list),
                verification-count: u0,
                accuracy-rating: u80,
                reputation-score: u75,
                active-status: true,
                verification-fee: u10000,
                response-time: u144,
                certifications-provided: (list)
            }
            (map-get? skill-verifiers { verifier: tx-sender })
        )))
            (map-set skill-verifiers
                { verifier: tx-sender }
                (merge verifier-profile { verification-count: (+ (get verification-count verifier-profile) u1) })
            )
        )
        
        (ok verified)
    )
)

;; Endorse a skill certification
(define-public (endorse-skill 
    (certification-id uint) 
    (endorsement-type (string-ascii 30))
    (endorsement-strength uint)
    (comments (optional (string-ascii 200)))
    )
    (let ((certification (unwrap! (map-get? skill-certifications { certification-id: certification-id }) ERR_NOT_FOUND)))
        (asserts! (not (is-eq tx-sender (get candidate certification))) ERR_NOT_AUTHORIZED)
        (asserts! (and (>= endorsement-strength u1) (<= endorsement-strength u10)) ERR_INVALID_SCORE)
        (asserts! (is-none (map-get? skill-endorsements { certification-id: certification-id, endorser: tx-sender })) ERR_ALREADY_EXISTS)
        
        ;; Create endorsement
        (map-set skill-endorsements
            { certification-id: certification-id, endorser: tx-sender }
            {
                endorsement-type: endorsement-type,
                endorsement-strength: endorsement-strength,
                endorsement-date: block-height,
                comments: comments,
                verified-collaboration: false
            }
        )
        
        ;; Update certification endorsement count
        (map-set skill-certifications
            { certification-id: certification-id }
            (merge certification { endorsements: (+ (get endorsements certification) u1) })
        )
        
        (ok true)
    )
)

;; =============================================================================
;; PUBLIC FUNCTIONS - EMPLOYER MATCHING
;; =============================================================================

;; Register employer profile
(define-public (register-employer-profile 
    (company-name (string-ascii 100))
    (industry (string-ascii 50))
    (company-size (string-ascii 20))
    (location (string-ascii 100))
    )
    (begin
        (asserts! (> (len company-name) u0) ERR_INVALID_SCORE)
        
        (map-set employer-profiles
            { employer: tx-sender }
            {
                company-name: company-name,
                industry: industry,
                company-size: company-size,
                reputation-score: u75, ;; Starting reputation
                successful-hires: u0,
                active-jobs: u0,
                payment-history: u80, ;; Starting payment history score
                verification-status: false,
                location: location,
                founded-date: block-height
            }
        )
        
        (ok true)
    )
)

;; Create matching request
(define-public (create-matching-request 
    (job-requirements (list 10 (string-ascii 50)))
    (minimum-scores (list 10 uint))
    (experience-level (string-ascii 20))
    (budget-min uint)
    (budget-max uint)
    (location-preference (string-ascii 100))
    (remote-acceptable bool)
    (urgency-level (string-ascii 10))
    )
    (let ((request-id (+ (var-get matching-request-counter) u1)))
        (asserts! (is-eq (len job-requirements) (len minimum-scores)) ERR_INVALID_SCORE)
        (asserts! (<= budget-min budget-max) ERR_INVALID_SCORE)
        (asserts! (is-some (map-get? employer-profiles { employer: tx-sender })) ERR_NOT_AUTHORIZED)
        
        ;; Create matching request
        (map-set matching-requests
            { request-id: request-id }
            {
                requester: tx-sender,
                job-requirements: job-requirements,
                minimum-scores: minimum-scores,
                experience-level: experience-level,
                budget-range: { min: budget-min, max: budget-max },
                location-preference: location-preference,
                remote-acceptable: remote-acceptable,
                urgency-level: urgency-level,
                request-date: block-height,
                status: "open",
                matched-candidates: (list)
            }
        )
        
        (var-set matching-request-counter request-id)
        (ok request-id)
    )
)

;; =============================================================================
;; PUBLIC FUNCTIONS - HIRING CONTRACTS
;; =============================================================================

;; Create hiring contract
(define-public (create-hiring-contract 
    (candidate principal)
    (job-description (string-ascii 500))
    (agreed-rate uint)
    (contract-type (string-ascii 20))
    (total-value uint)
    (milestones (list 5 { description: (string-ascii 200), amount: uint, completed: bool }))
    )
    (let ((contract-id (+ (var-get hiring-contract-counter) u1)))
        (asserts! (is-some (map-get? employer-profiles { employer: tx-sender })) ERR_NOT_AUTHORIZED)
        (asserts! (is-some (map-get? candidate-profiles { candidate: candidate })) ERR_NOT_FOUND)
        (asserts! (> total-value u0) ERR_INVALID_SCORE)
        
        ;; Create hiring contract
        (map-set hiring-contracts
            { contract-id: contract-id }
            {
                employer: tx-sender,
                candidate: candidate,
                job-description: job-description,
                agreed-rate: agreed-rate,
                contract-type: contract-type,
                start-date: block-height,
                end-date: (some (+ block-height CONTRACT_DURATION)),
                milestones: milestones,
                total-value: total-value,
                escrow-amount: u0,
                status: "pending",
                completion-rating: none
            }
        )
        
        (var-set hiring-contract-counter contract-id)
        (ok contract-id)
    )
)

;; Accept hiring contract (candidate)
(define-public (accept-hiring-contract (contract-id uint))
    (let ((contract (unwrap! (map-get? hiring-contracts { contract-id: contract-id }) ERR_NOT_FOUND)))
        (asserts! (is-eq tx-sender (get candidate contract)) ERR_NOT_AUTHORIZED)
        (asserts! (is-eq (get status contract) "pending") ERR_CONTRACT_EXPIRED)
        
        (map-set hiring-contracts
            { contract-id: contract-id }
            (merge contract { status: "active" })
        )
        
        (ok true)
    )
)

;; Complete milestone
(define-public (complete-milestone (contract-id uint) (milestone-index uint))
    (let ((contract (unwrap! (map-get? hiring-contracts { contract-id: contract-id }) ERR_NOT_FOUND)))
        (asserts! (is-eq tx-sender (get candidate contract)) ERR_NOT_AUTHORIZED)
        (asserts! (is-eq (get status contract) "active") ERR_CONTRACT_EXPIRED)
        
        ;; This is a simplified milestone completion - in a real implementation,
        ;; you would need to properly update the milestone list
        (ok true)
    )
)

;; =============================================================================
;; READ-ONLY FUNCTIONS
;; =============================================================================

;; Get skill certification
(define-read-only (get-skill-certification (certification-id uint))
    (map-get? skill-certifications { certification-id: certification-id })
)

;; Get candidate profile
(define-read-only (get-candidate-profile (candidate principal))
    (map-get? candidate-profiles { candidate: candidate })
)

;; Get employer profile
(define-read-only (get-employer-profile (employer principal))
    (map-get? employer-profiles { employer: employer })
)

;; Get matching request
(define-read-only (get-matching-request (request-id uint))
    (map-get? matching-requests { request-id: request-id })
)

;; Get hiring contract
(define-read-only (get-hiring-contract (contract-id uint))
    (map-get? hiring-contracts { contract-id: contract-id })
)

;; Get platform statistics
(define-read-only (get-platform-stats)
    {
        total-certifications: (var-get skill-certification-counter),
        total-matching-requests: (var-get matching-request-counter),
        total-hiring-contracts: (var-get hiring-contract-counter),
        total-verifiers: (var-get verifier-counter)
    }
)

;; Check if skill is verified
(define-read-only (is-skill-verified (certification-id uint))
    (match (map-get? skill-certifications { certification-id: certification-id })
        certification (get verified certification)
        false
    )
)


;; title: skill-verification-and-employer-matching
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

