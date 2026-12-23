(uiop:define-package ergo-slot/tests
  (:use #:cl
        #:ergo-slot
        #:fiveam))

(in-package :ergo-slot/tests)

(def-suite* ergo-slot
  :description "Test suite for ergo-slot (all slot access macros).")

;; NOTE: To run this test file, execute `(asdf:test-system :ergo-slot)' in your Lisp.

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defclass person ()
    ((name :initarg :name :reader name :writer set-name)
     (birthdate :initarg :birthdate :reader birthdate :writer (setf birthdate))))

  ;; TODO: useful to test case of no applicable selectors (try the following with slot-accessors)
  ;; dedicate a test case for it after the main functional test cases.
  #+nil
  (defclass person ()
    ((name :initarg :name :reader name)
     (birthdate :initarg :birthdate :reader birthdate)))

  (defclass artist (person)
    ((name :initarg :name :reader name :accessor also-artist-name)
     (craft :initarg :craft :accessor craft)))

  (defclass geographical-area ()
    ((name :initarg :name :reader name)
     (region :initarg :region :accessor geo-region :writer (setf the-region))))

  (defclass city (geographical-area)
    ((name :initarg :name :accessor name))))

;;
;; let-slot-values test cases
;;

(test test-let-slot-values-1
  "Testing let-slot-values macro: reading slot values correctly, updating only affects local binding."
  (let ((john (make-instance 'person :name "John" :birthdate '(20 12 1990))))
    (let-slot-values ((the-name name) (the-birthdate birthdate)) john
      (is (equal the-name "John"))
      (is (equal the-birthdate '(20 12 1990)))
      (setf the-name "Joe")
      (setf the-birthdate '(30 1 2000))
      (is (equal the-name "Joe"))
      (is (equal the-birthdate '(30 1 2000))))
    (let-slot-values ((the-name name) (the-birthdate birthdate)) john
      (is (equal the-name "John"))
      (is (equal the-birthdate '(20 12 1990))))))
;;
;; let-slot-readers test cases
;;

(test test-let-slot-readers-1
  "Testing let-slot-readers macro: reading slot values correctly, updating only affects local binding."
  (let ((john (make-instance 'person :name "John" :birthdate '(20 12 1990))))
    (let-slot-readers ((the-name name) (the-birthdate birthdate)) john
      (is (equal the-name "John"))
      (is (equal the-birthdate '(20 12 1990)))
      (setf the-name "Joe")
      (setf the-birthdate '(30 1 2000))
      (is (equal the-name "Joe"))
      (is (equal the-birthdate '(30 1 2000))))
    (let-slot-readers ((the-name name) (the-birthdate birthdate)) john
      (is (equal the-name "John"))
      (is (equal the-birthdate '(20 12 1990))))))

;;
;; let-xyz-slot-values macros
;;

(define-let-slot-values person)

(define-let-slot-values person
  :macro-name let-person-slot-values-alt
  :excluded-slots (birthdate))

(define-let-slot-values person
  :macro-name let-person-slot-values-alt2
  :introspection-p nil
  :include-inherited-slots-p nil
  :slot-keys-and-names ((the-birthdate birthdate) (the-name name)))

(define-let-slot-values artist)

(define-let-slot-values artist
  :macro-name let-artist-slot-values-alt
  :excluded-slots (birthdate))

(define-let-slot-values artist
  :macro-name let-artist-slot-values-alt2
  :include-inherited-slots-p nil)

;;
;; let-xyz-slot-values test cases
;;

(test test-let-xyz-slot-values-1
  "Testing let-xyz-slot-values macro: default config, reading slot values correctly."
  (let ((john (make-instance 'person :name "John" :birthdate '(20 12 1990))))
    (let-person-slot-values (:name name :birthdate birthdate) (john)
      (is (equal name "John"))
      (is (equal birthdate '(20 12 1990))))))

(test test-let-xyz-slot-values-1_1
  "Testing let-xyz-slot-values macro: updating binding affects only local copy, not the object itself."
  (let ((john (make-instance 'person :name "John" :birthdate '(20 12 1990))))
    (let-person-slot-values (:name name :birthdate birthdate) (john)
      (is (equal name "John"))
      (is (equal birthdate '(20 12 1990)))
      (setf name "Joe")
      (is (equal name "Joe")))
    (let-person-slot-values (:name name) (john)
      (is (equal name "John")))))

(test test-let-xyz-slot-values-2
  "Testing let-xyz-slot-values macro: alternative macro name, excluding one slot."
  (let ((john (make-instance 'person :name "John" :birthdate '(20 12 1990))))
    (let-person-slot-values-alt (:name name) (john)
      (is (equal name "John")))))

(test test-let-xyz-slot-values-3
  "Testing let-xyz-slot-values macro: type checking rejects invalid object type."
  (let ((london (make-instance 'city :name "London")))
    (signals simple-type-error
      (let-person-slot-values (:name name) (london)
        (format t "Person name: ~a.%" name)))))

(test test-let-xyz-slot-values-4
  "Testing let-xyz-slot-values macro: slots specified manually (no introspection)."
  (let ((john (make-instance 'person :name "John" :birthdate '(20 12 1990))))
    (let-person-slot-values-alt2 (:the-name name :the-birthdate birthdate) (john)
      (is (equal name "John"))
      (is (equal birthdate '(20 12 1990))))))

(test test-let-xyz-slot-values-5
  "Testing let-xyz-slot-values macro: inheriting parent, correct omission of repeated slot (name)."
  (let ((john (make-instance 'artist :name "John" :craft 'musician :birthdate '(20 12 1990))))
    (let-artist-slot-values (:name name :craft craft :birthdate birthdate) (john)
      (is (equal name "John"))
      (is (equal birthdate '(20 12 1990)))
      (is (equal craft 'musician)))))

(test test-let-xyz-slot-values-6
  "Testing let-xyz-slot-values macro: inheriting parents, excluding one slot."
  (let ((john (make-instance 'artist :name "John" :craft 'musician :birthdate '(20 12 1990))))
    ;; note that birthdate is not available as a key (excluded)
    (let-artist-slot-values-alt (:name name :craft craft) (john)
      (is (equal name "John"))
      (is (equal craft 'musician)))))

(test test-let-xyz-slot-values-7
  "Testing let-xyz-slot-values macro: not inheriting parents."
  (let ((john (make-instance 'artist :name "John" :craft 'musician :birthdate '(20 12 1990))))
    ;; note that birthdate is not available as a key (not inherited)
    (let-artist-slot-values-alt2 (:name name :craft craft) (john)
      (is (equal name "John"))
      (is (equal craft 'musician)))))

;;
;; let-xyz-slot-readers macros
;;

(define-let-slot-readers person)

(define-let-slot-readers person
  :macro-name let-person-slot-readers-alt
  :excluded-slots (birthdate))

(define-let-slot-readers person
  :macro-name let-person-slot-readers-alt2
  :introspection-p nil
  :include-inherited-slots-p nil
  :slot-keys-and-readers ((the-name name) (the-birthdate birthdate)))

(define-let-slot-readers artist)

(define-let-slot-readers artist
  :macro-name let-artist-slot-readers-alt
  :excluded-slots (birthdate))

(define-let-slot-readers artist
  :macro-name let-artist-slot-readers-alt2
  :include-inherited-slots-p nil)

(define-let-slot-readers artist
  :macro-name let-artist-slot-readers-alt3
  :use-slot-names-as-keys-p t
  :excluded-readers (name))

;;
;; let-xyz-slot-readers test cases
;;

(test test-let-xyz-slot-readers-1
  "Testing let-xyz-slot-readers macro: default config, reading slot values correctly."
  (let ((john (make-instance 'person :name "John" :birthdate '(20 12 1990))))
    (let-person-slot-readers (:name name :birthdate birthdate) (john)
      (is (equal name "John"))
      (is (equal birthdate '(20 12 1990))))))

(test test-let-xyz-slot-readers-1_1
  "Testing let-xyz-slot-readers macro: updating binding affects only local copy, not the object itself."
  (let ((john (make-instance 'person :name "John" :birthdate '(20 12 1990))))
    (let-person-slot-readers (:name name :birthdate birthdate) (john)
      (is (equal name "John"))
      (is (equal birthdate '(20 12 1990)))
      (setf name "Joe")
      (is (equal name "Joe")))
    (let-person-slot-values (:name name) (john)
      (is (equal name "John")))))

(test test-let-xyz-slot-readers-2
  "Testing let-xyz-slot-readers macro: alternative macro name, excluding one slot."
  (let ((john (make-instance 'person :name "John" :birthdate '(20 12 1990))))
    (let-person-slot-readers-alt (:name name) (john)
      (is (equal name "John")))))

(test test-let-xyz-slot-readers-3
  "Testing let-xyz-slot-readers macro: type checking rejects invalid object type."
  (let ((london (make-instance 'city :name "London")))
    (signals simple-type-error
      (let-person-slot-readers (:name name) (london)
        (format t "Person name: ~a.%" name)))))

(test test-let-xyz-slot-readers-4
  "Testing let-xyz-slot-readers macro: slots specified manually (no introspection)."
  (let ((john (make-instance 'person :name "John" :birthdate '(20 12 1990))))
    (let-person-slot-readers-alt2 (:the-name name :the-birthdate birthdate) (john)
      (is (equal name "John"))
      (is (equal birthdate '(20 12 1990))))))

(test test-let-xyz-slot-readers-5
  "Testing let-xyz-slot-readers macro: inheriting parent, correct omission of repeated slot (name)."
  (let ((john (make-instance 'artist :name "John" :craft 'musician :birthdate '(20 12 1990))))
    (let-artist-slot-readers (:name name :craft craft :birthdate birthdate) (john)
      (is (equal name "John"))
      (is (equal birthdate '(20 12 1990)))
      (is (equal craft 'musician)))))

(test test-let-xyz-slot-readers-6
  "Testing let-xyz-slot-readers macro: inheriting parents, excluding one slot."
  (let ((john (make-instance 'artist :name "John" :craft 'musician :birthdate '(20 12 1990))))
    ;; note that birthdate is not available as a key (excluded)
    (let-artist-slot-readers-alt (:name name :craft craft) (john)
      (is (equal name "John"))
      (is (equal craft 'musician)))))

(test test-let-xyz-slot-readers-7
  "Testing let-xyz-slot-readers macro: not inheriting parents."
  (let ((john (make-instance 'artist :name "John" :craft 'musician :birthdate '(20 12 1990))))
    ;; note that birthdate is not available as a key (not inherited)
    (let-artist-slot-readers-alt2 (:name name :craft craft) (john)
      (is (equal name "John"))
      (is (equal craft 'musician)))))

(test test-let-xyz-slot-readers-8
  "Testing let-xyz-slot-readers macro: validating USE-SLOT-NAMES-AS-KEYS-P AND EXCLUDED-READERS."
  (let ((john (make-instance 'artist :name "John" :craft 'musician :birthdate '(20 12 1990))))
    (let-artist-slot-readers-alt3 (:name name :craft craft) (john)
      (is (equal name "John"))
      (is (equal craft 'musician)))))


;;
;; with-xyz-slot-values macros
;;

(define-with-slot-values person)

(define-with-slot-values person
  :macro-name with-person-slot-values-alt
  :excluded-slots (birthdate))

(define-with-slot-values person
  :macro-name with-person-slot-values-alt2
  :introspection-p nil
  :include-inherited-slots-p nil
  :slot-keys-and-names ((the-name name) (the-birthdate birthdate)))

(define-with-slot-values artist)

(define-with-slot-values artist
  :macro-name with-artist-slot-values-alt
  :excluded-slots (birthdate))

(define-with-slot-values artist
  :macro-name with-artist-slot-values-alt2
  :include-inherited-slots-p nil)


;;
;; with-xyz-slot-values test cases
;;

(test test-with-xyz-slot-values-1
  "Testing with-xyz-slot-values macro: default config, reading/writing slot values correctly."
  (let ((john (make-instance 'person :name "John" :birthdate '(20 12 1990))))
    (with-person-slot-values (:name name :birthdate birthdate) (john)
      (is (equal name "John"))
      (is (equal birthdate '(20 12 1990)))
      (setf name "Joe"
            birthdate '(30 1 2000)))
    (with-person-slot-values (:name name :birthdate birthdate) (john)
      (is (equal name "Joe"))
      (is (equal birthdate '(30 1 2000))))))

(test test-with-xyz-slot-values-2
  "Testing with-xyz-slot-values macro: alternative macro name, excluding one slot."
  (let ((john (make-instance 'person :name "John" :birthdate '(20 12 1990))))
    (with-person-slot-values-alt (:name name) (john)
      (is (equal name "John")))))

(test test-with-xyz-slot-values-3
  "Testing with-xyz-slot-values macro: type checking rejects invalid object type."
  (let ((london (make-instance 'city :name "London")))
    (signals simple-type-error
      (with-person-slot-values (:name name) (london)
        (format t "Person name: ~a.%" name)))))

(test test-with-xyz-slot-values-4
  "Testing with-xyz-slot-values macro: slots specified manually (no introspection)."
  (let ((john (make-instance 'person :name "John" :birthdate '(20 12 1990))))
    (with-person-slot-values-alt2 (:the-name name :the-birthdate birthdate) (john)
      (is (equal name "John"))
      (is (equal birthdate '(20 12 1990)))
      (setf name "Joe"
            birthdate '(30 1 2000)))
    (with-person-slot-values (:name name :birthdate birthdate) (john)
      (is (equal name "Joe"))
      (is (equal birthdate '(30 1 2000))))))

(test test-with-xyz-slot-values-5
  "Testing with-xyz-slot-values macro: inheriting parent, correct omission of repeated slot (name)."
  (let ((john (make-instance 'artist :name "John" :craft 'musician :birthdate '(20 12 1990))))
    (with-artist-slot-values (:name name :craft craft :birthdate birthdate) (john)
      (setf name "Joe"
            craft 'painter
            birthdate '(30 1 2000)))
    (with-artist-slot-values (:name name :craft craft :birthdate birthdate) (john)
      (is (equal name "Joe"))
      (is (equal birthdate '(30 1 2000)))
      (is (equal craft 'painter)))))

(test test-with-xyz-slot-values-6
  "Testing with-xyz-slot-values macro: inheriting parents, excluding one slot."
  (let ((john (make-instance 'artist :name "John" :craft 'musician :birthdate '(20 12 1990))))
    ;; note that birthdate is not available as a key (excluded)
    (with-artist-slot-values-alt (:name name :craft craft) (john)
      (setf name "Joe"
            craft 'painter))
    (with-artist-slot-values-alt (:name name :craft craft) (john)
      (is (equal name "Joe"))
      (is (equal craft 'painter)))))

(test test-with-xyz-slot-values-7
  "Testing with-xyz-slot-values macro: not inheriting parents."
  (let ((john (make-instance 'artist :name "John" :craft 'musician :birthdate '(20 12 1990))))
    ;; note that birthdate is not available as a key (not inherited)
    (with-artist-slot-values-alt2 (:name name :craft craft) (john)
      (setf name "Joe"
            craft 'painter))
    (with-artist-slot-values-alt2 (:name name :craft craft) (john)
      (is (equal name "Joe"))
      (is (equal craft 'painter)))))


;;
;; with-xyz-slot-accessors macros
;;

(define-with-slot-accessors person)

(define-with-slot-accessors person
  :macro-name with-person-slot-accessors-alt
  :excluded-slots (name))

(define-with-slot-accessors person
  :macro-name with-person-slot-accessors-alt2
  :introspection-p nil
  :include-inherited-slots-p nil
  :slot-keys-and-accessors ((the-birthdate birthdate)))

(define-with-slot-accessors city)

(define-with-slot-accessors city
  :macro-name with-city-slot-accessors-alt1
  :excluded-accessors (geo-region))

(define-with-slot-accessors city
  :macro-name with-city-slot-accessors-alt2
  :include-inherited-slots-p nil)

;;
;; with-xyz-slot-accessors test cases
;;

(test test-with-xyz-slot-accessors-1
  "Testing with-xyz-slot-accessors macro: default config, reading/writing slot values correctly. Also
demonstrate that SETFable writers are covered (e.g. `:writer (setf birthdate)`)."
  (let ((john (make-instance 'person :name "John" :birthdate '(20 12 1990))))
    (with-person-slot-accessors (:birthdate birthdate) (john)
      (is (equal birthdate '(20 12 1990)))
      (setf birthdate '(30 1 2000)))
    (let-person-slot-values (:name name :birthdate birthdate) (john)
      (is (equal name "John"))
      (is (equal birthdate '(30 1 2000))))))

(test test-with-xyz-slot-accessors-2
  "Testing with-xyz-slot-accessors macro: alternative macro name, excluding one slot (doesn't have an
accessor defined anyway)."
  (let ((john (make-instance 'person :name "John" :birthdate '(20 12 1990))))
    (with-person-slot-accessors-alt (:birthdate birthdate) (john)
      (is (equal birthdate '(20 12 1990)))
      (setf birthdate '(30 1 2000)))
    (with-person-slot-values (:name name :birthdate birthdate) (john)
      (is (equal birthdate '(30 1 2000))))))

(test test-with-xyz-slot-accessors-3
  "Testing with-xyz-slot-accessors macro: type checking rejects invalid object type."
  (let ((london (make-instance 'city :name "London")))
    (signals simple-type-error
      (with-person-slot-accessors (:birthdate birthdate) (london)
        (format t "Person birthdate: ~a.%" birthdate)))))

(test test-with-xyz-slot-accessors-4
  "Testing with-xyz-slot-accessors macro: slots specified manually (no introspection)."
  (let ((john (make-instance 'person :name "John" :birthdate '(20 12 1990))))
    (with-person-slot-accessors-alt2 (:the-birthdate birthdate) (john)
      (is (equal birthdate '(20 12 1990)))
      (setf birthdate '(30 1 2000)))
    (with-person-slot-values (:name name :birthdate birthdate) (john)
      (is (equal birthdate '(30 1 2000))))))

(test test-with-xyz-slot-accessors-5
  "Testing with-xyz-slot-accessors macro: inheriting parent, correct omission of repeated slot (name)."
  (let ((our-city (make-instance 'city :name "Paris" :region 'europe)))
    (with-city-slot-accessors (:name name :geo-region region) (our-city)
      (is (equal name "Paris"))
      (is (equal region 'europe))
      (setf name "Tokyo"
            region 'asia))
    (with-city-slot-accessors (:name name :geo-region region) (our-city)
      (is (equal name "Tokyo"))
      (is (equal region 'asia)))))

(test test-with-xyz-slot-accessors-6
  "Testing with-xyz-slot-accessors macro: inheriting parents, excluding one accessor."
  (let ((our-city (make-instance 'city :name "Paris" :region 'europe)))
    (with-city-slot-accessors-alt1 (:name name) (our-city)
      (is (equal name "Paris"))
      (setf name "Tokyo"))
    (with-city-slot-accessors (:name name :geo-region region) (our-city)
      (setf region 'asia)
      (is (equal name "Tokyo"))
      (is (equal region 'asia)))))

(test test-with-xyz-slot-accessors-7
  "Testing with-xyz-slot-accessors macro: not inheriting parents."
  (let ((our-city (make-instance 'city :name "Paris" :region 'europe)))
    (with-city-slot-accessors-alt2 (:name name) (our-city)
      (is (equal name "Paris"))
      (setf name "Tokyo"))
    (with-city-slot-accessors (:name name :geo-region region) (our-city)
      (setf region 'asia)
      (is (equal name "Tokyo"))
      (is (equal region 'asia)))))


;;
;; with-xyz-slot-writers macros
;;
(define-with-slot-writers person
  :introspection-p nil
  :include-inherited-slots-p nil
  :slot-keys-and-writers ((the-birthdate birthdate)))

(define-with-slot-writers city
  ;; note that we have another writer for the same slot (THE-REGION)
  :excluded-writers (geo-region))

(define-with-slot-writers city
  :macro-name with-city-slot-writers-alt1
  :excluded-writers (the-region))

(define-with-slot-writers city
  :macro-name with-city-slot-writers-alt2
  :include-inherited-slots-p nil)

;;
;; with-xyz-slot-writers test cases
;;

(test test-with-xyz-slot-writers-1
  "Testing with-xyz-slot-writers macro: default config, writing slot values correctly. Also
demonstrate that SETFable writers are covered (e.g. `:writer (setf the-region)`). Also tests writer
exclusion."
  (let ((our-city (make-instance 'city :name "Paris" :region 'europe)))
    (with-city-slot-writers (:name name :the-region region) (our-city)
      (setf name "Tokyo"
            region 'asia))
    (with-city-slot-accessors (:name name :geo-region region) (our-city)
      (is (equal name "Tokyo"))
      (is (equal region 'asia)))))

(test test-with-xyz-slot-writers-2
  "Testing with-xyz-slot-writers macro: type checking rejects invalid object type."
  (let ((italy (make-instance 'geographical-area :name "Italy")))
    (signals simple-type-error
      (with-city-slot-writers (:name name) (italy)
        (format t "City name: ~a.%" italy)))))

(test test-with-xyz-slot-writers-3
  "Testing with-xyz-slot-accessors macro: slots specified manually (no introspection)."
  (let ((john (make-instance 'person :name "John" :birthdate '(20 12 1990))))
    (with-person-slot-writers (:the-birthdate birthdate) (john)
      (is (equal birthdate '(20 12 1990)))
      (setf birthdate '(30 1 2000)))
    (with-person-slot-values (:name name :birthdate birthdate) (john)
      (is (equal birthdate '(30 1 2000))))))

(test test-with-xyz-slot-writers-4
  "Testing with-xyz-slot-writers macro: inheriting parents, excluding SETFable writer."
  (let ((our-city (make-instance 'city :name "Paris" :region 'europe)))
    (with-city-slot-writers-alt1 (:name name :geo-region region) (our-city)
      (setf name "Tokyo"
            region 'asia))
    (with-city-slot-accessors (:name name :geo-region region) (our-city)
      (is (equal name "Tokyo"))
      (is (equal region 'asia)))))

(test test-with-xyz-slot-writers-5
  "Testing with-xyz-slot-writers macro: not inheriting parents."
  (let ((our-city (make-instance 'city :name "Paris" :region 'europe)))
    (with-city-slot-writers-alt2 (:name name) (our-city)
      (setf name "Tokyo"))
    (with-city-slot-accessors (:name name :geo-region region) (our-city)
      (is (equal name "Tokyo")))))


