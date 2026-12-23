(uiop:define-package ergo-slot
  (:use #:cl #:ergo-slot/introspection)
  (:export #:let-slot-values
           #:let-slot-readers
           #:define-let-slot-values
           #:define-let-slot-readers
           #:define-with-slot-values
           #:define-with-slot-writers ;; included for completeness - may be confusing and of less value
           #:define-with-slot-accessors))

(in-package #:ergo-slot)

;;; macros and macro generators that enhance slot access
;;; MOVE TO README: Specialized generators for WITH-* macros that are aware of the specific class' slots.

(defmacro let-slot-values ((&rest vars-and-slot-names) obj &body body)
  "Macro receiving a list of elements in the form (slot-var slot-name), and expanding into code that
LET-binds each slot value to corresponding `slot-var`, around `body`.
This may be useful as alternative to WITH-SLOTS, in cases where the slots are to be read and not
modified, and we want to avoid the cost of reading the slot over and over (e.g. in tight loops).
Note: it may be used with structs in implementations that support SLOT-VALUE for structs
(implementation-dependent)."
  `(let ,(loop for (slot-var slot-name) in vars-and-slot-names
               collect `(,slot-var (slot-value ,obj ',slot-name)))
     ,@body))

(defmacro let-slot-readers ((&rest vars-and-slot-readers) obj &body body)
  "Macro receiving a list of elements in the form (slot-var slot-reader), and expanding into code that
LET-binds each slot value (by calling `slot-reader`) to corresponding `slot-var`, around `body`.
This is similar to `let-slots`, except that it calls the readers instead of the SLOT-VALUE function.
Note: since it uses readers rather than slot names, it can be used with structs as well as classes
(implementation-independent).
Note: when we say 'reader', we mean in general functions defined as either :reader or :accessor."
  `(let ,(loop for (slot-var slot-reader) in vars-and-slot-readers
               collect `(,slot-var (,slot-reader ,obj)))
     ,@body))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun prepare-slot-access-form (form-name obj-sym-name slot-mapping actual-args body)
    "Prepare a WITH-SLOTS/WITH-ACCESSORS-style form, based on details provided by higher-level macros.
By 'style', we mean the same structure as these forms, which also `let-slot-readers` and other macros in
this package copy. That's why we could capture this common structure and generate it using this single
function.
Example usage:
  (prepare-slot-access-form 'let-slot-readers
                            'my-obj
                            '((red color-red) (green color-green) (blue color-blue))
                            '(:green gg :red rr)
                            '((print rr) (print gg)))"
    (let ((bindings (loop for (key var-name) on actual-args by #'cddr
                          for entry = (assoc key slot-mapping :key #'string :test #'string=)
                          when entry collect `(,var-name ,(second entry)))))
      `(,form-name ,bindings ,obj-sym-name
                   ,@body)))

  #+nil
  (deftype key-source ()
    "Specifies what to use as key source for the macro keyword arguments."
    '(or null (member :use-slot-name :use-access-selector-fn)))

  (defun prepare-slot-keys-and-access-functions (class-specifier include-inherited-slots-p
                                                 excluded-slots excluded-accesses
                                                 access-selector-fn use-slot-names-as-keys-p)
    "Prepare arguments' key and value for slots, based on introspection."
    (let ((all-slot-details (retrieve-class-slot-details
                             class-specifier :include-inherited-slots-p include-inherited-slots-p)))
      (loop for slot-details of-type slot-details in all-slot-details
            for slot-name = (slot-name slot-details)
            append (unless (member slot-name excluded-slots)
                     (let ((accesses (funcall access-selector-fn slot-details)))
                       (etypecase accesses
                         ;; case no such accesses are defined for slot (e.g. no readers)
                         (null nil)
                         ;; used when access-selector-fn selects readers, accessors (since a slot may
                         ;; have multiple of these
                         (cons (loop for access-function-name in accesses
                                     unless (member access-function-name excluded-accesses)
                                       collect (list (if use-slot-names-as-keys-p
                                                         slot-name
                                                         access-function-name)
                                                     access-function-name)))
                         ;; used when access-selector-fn selects slot-name (since a slot has only one
                         ;; name)
                         (symbol (list (list (if use-slot-names-as-keys-p
                                                 slot-name
                                                 accesses)
                                             accesses))))))))))

;; low-level macro for use by the user interface macros
(defmacro define-slot-access-macro (class-specifier low-level-slot-access-form macro-name
                                    &key
                                      (introspection-p t)
                                      (include-inherited-slots-p t)
                                      access-selector-fn
                                      use-slot-names-as-keys-p
                                      excluded-slots
                                      excluded-accesses
                                      (slot-mapping nil))
  "Defines a slot access macro for class specified with `class-specifier`. The
`low-level-slot-access-form` argument specifies the low-level form that the generated macro will expand
into. Examples include LET-SLOT-READERS and WITH-ACCESSORS.
The generated macro's name is specified by `macro-name`. A typical value would be something like
LET-RGB-SLOT-READERS.
The slot access will either be determined via introspection, or specified by the `slot-mapping`
argument. In case of intospection, the `access-selector-fn` specifies a FUNCALL-able function that maps a
`slot-details` object to corresponding access or list of accesses (e.g. list of reader functions).
The `use-slot-names-as-keys-p` specifies whether to use the slot names as keys in the generated macro's
keyword arguments. If not set (default), the access names (e.g. reader names) are used instead.
Each element in `slot-mapping should be a list in the form (key val). `key`specifies the keyword argument
to use in the generated macro, and `val` must match the corresponding slot's mapping (e.g. slot name,
reader function name, accessor function name), as defined in the defclass form.
The arguments `excluded-slots` and `excluded-accesses` could be specified along with the
`introspection-p` option to exclude some slots and/or mappings (e.g. specific reader functions) from the
generated macro. Note that `excluded-accesses` is not applicable when the access is the slot name itself.
The generated macro will have an argument to add an instance type check (`ensure-type-p`). NIL means the
macro invocation will not fail if called on instances of other classes, that happen to have identical
accessors. Otherwise, a CHECK-TYPE form is included.
Example usage (assuming an RGB class is defined with slot readers `rgb-red`, `rgb-green`, `rgb-blue`):
  (define-slot-access-macro rgb let-rgb-slot-readers let-slot-readers let-rgb-slot-readers
                            :slot-mapping ((r rgb-red) (g rgb-green) (b rgb-blue)))
This would define a `let-rgb-slot-readers` macro that can be used as follows:
  (let-rgb-slot-readers my-color (:r rr :g gg :b bb)
    (list 'color-components-are rr gg bb))"
  (when (and introspection-p slot-mapping)
    (error "The introspection-p and slot-mapping arguments are mutually-exclusive!"))
  (when (and include-inherited-slots-p slot-mapping)
    (error "The include-inherited-slots-p flag is not applicable!"))
  (when (and (or excluded-accesses excluded-slots) slot-mapping)
    (error "The excluded-accesses and excluded-slots arguments are not applicable!"))
  (when introspection-p
    (setf slot-mapping (prepare-slot-keys-and-access-functions class-specifier
                                                               include-inherited-slots-p
                                                               excluded-slots
                                                               excluded-accesses
                                                               access-selector-fn
                                                               use-slot-names-as-keys-p)))
  (unless slot-mapping
    (error "No applicable slots satisfying selector ~a found for class ~a!"
           access-selector-fn class-specifier))
  (when (/= (length slot-mapping)
            (length (remove-duplicates slot-mapping :key #'first)))
    (error "Duplicate key found in slot mappings for keys ~a!~%" (mapcar #'first slot-mapping)))
  (Let* ((class (retrieve-class-from-specifier class-specifier))
         (class-name (class-name class))
         ;(macro-name (funcall macro-name-gen-fn class-specifier low-level-slot-access-form))
         (slot-keys (mapcar (lambda (entry)
                              (intern (string (first entry)) *package*))
                            slot-mapping)))
    (format t "~%Generating macro: ~a.~%" macro-name)
    `(defmacro ,macro-name ((&whole actual-reader-args &key ,@slot-keys)
                            (obj &key (ensure-type-p t))
                            &body body)
       (declare (ignore ,@slot-keys))
       (if ensure-type-p
           (let ((obj-sym (gensym)))
             `(let ((,obj-sym ,obj))
                (check-type ,obj-sym ,',class-name)
                ;; inner lexical scope, after check-type has possibly SETFed outer (via a store-value
                ;; restart - the idea is that the outer value may not be initially in the correct type
                (let ((,obj-sym ,obj-sym))
                  (declare (type ,',class-name ,obj-sym))
                  ,(prepare-slot-access-form ',low-level-slot-access-form
                                             obj-sym
                                             ',slot-mapping
                                             actual-reader-args
                                             body))))
           (prepare-slot-access-form ',low-level-slot-access-form
                                     obj
                                     ',slot-mapping
                                     actual-reader-args
                                     body)))))

;; the following macros have very similar structure, but I may not refactor to keep things simple
(defmacro define-let-slot-values (class-specifier &key
                                                    (macro-name :default)
                                                    (introspection-p t)
                                                    (include-inherited-slots-p t)
                                                    excluded-slots
                                                    (slot-keys-and-names nil))
  "Defines a LET-XYZ-SLOT-VALUES macro for class specified with `class-specifier`.
The generated macro's name depends on the argument `macro-name`. :DEFAULT means it will be determined
based on the class name (e.g. LET-RGB-SLOT-VALUES), otherwise, the value supplied by the user is used.
The slot access will either be determined via introspection, or specified by the `slot-keys-and-names`
argument.
Each element in `slot-keys-and-names` should be a list in the form (key val). `key` specifies the keyword
argument to use in the generated macro, and `val` must match the corresponding slot's name.
The `include-inherited-slots-p` specifies whether to include all inherited slots, or only the slots
defined for the specified class.
The `excluded-slots` argument could be specified along with the `introspection-p` option to exclude some
slots from the generated macro.
The generated macro will have an argument to add an instance type check (`ensure-type-p`). NIL means the
macro invocation will not fail if called on instances of other classes, that happen to have identical
accessors. Otherwise, a CHECK-TYPE form is included.
Example usage (assuming an RGB class is defined with slot names `red`, `green`, `blue`):
  (define-let-slot-values rgb :introspection-p nil
                              :slot-keys-and-names ((r red) (g green) (b blue)))
This would define a `let-rgb-slot-values` macro that can be used as follows:
  (let-rgb-slot-values my-color (:r rr :g gg :b bb)
    (list 'color-components-are rr gg bb))"
  (when (eq macro-name :default)
    (let* ((class (retrieve-class-from-specifier class-specifier))
           (class-name (class-name class)))
      (setf macro-name (intern (concatenate 'string "LET-" (string class-name) "-SLOT-VALUES")))))
  `(define-slot-access-macro ,class-specifier let-slot-values ,macro-name
     :introspection-p ,introspection-p
     :include-inherited-slots-p ,include-inherited-slots-p
     :access-selector-fn ,(when introspection-p 'slot-name)
     :slot-mapping ,slot-keys-and-names
     :excluded-slots ,excluded-slots))

(defmacro define-let-slot-readers (class-specifier &key
                                                     (macro-name :default)
                                                     (introspection-p t)
                                                     (use-slot-names-as-keys-p nil)
                                                     (include-inherited-slots-p t)
                                                     excluded-slots
                                                     excluded-readers
                                                     (slot-keys-and-readers nil))
  "Defines a LET-XYZ-SLOT-READERS macro for class specified with `class-specifier`.
The generated macro's name depends on the argument `macro-name`. :DEFAULT means it will be determined
based on the class name (e.g. LET-RGB-SLOT-READERS), otherwise, the value supplied by the user is used.
The slot access will either be determined via introspection, or specified by the `slot-keys-and-readers`
argument.
The `use-slot-names-as-keys-p` specifies whether to use the slot names as keys in the generated macro's
keyword arguments. If not set (default), the reader names are used instead.
Each element in `slot-keys-and-readers` should be a list in the form (key val). `key` specifies the
keyword argument to use in the generated macro, and `val` must match the corresponding slot's reader.
The `include-inherited-slots-p` specifies whether to include all inherited slots, or only the slots
defined for the specified class.
The arguments `excluded-slots` and `excluded-readers` could be specified along with the
`introspection-p` option to exclude some slots and/or readers from the generated macro.
The generated macro will have an argument to add an instance type check (`ensure-type-p`). NIL means the
macro invocation will not fail if called on instances of other classes, that happen to have identical
accessors. Otherwise, a CHECK-TYPE form is included.
Example usage (assuming an RGB class is defined with slot readers `rgb-red`, `rgb-green`, `rgb-blue`):
  (define-let-slot-readers rgb :introspection-p nil
                               :slot-keys-and-readers ((r rgb-red) (g rgb-green) (b rgb-blue)))
This would define a `let-rgb-slot-readers` macro that can be used as follows:
  (let-rgb-slot-readers my-color (:r rr :g gg :b bb)
    (list 'color-components-are rr gg bb))"
  (declare (type boolean use-slot-names-as-keys-p))
  (unless introspection-p
    (when use-slot-names-as-keys-p
      (error "use-slot-names-as-keys-p argument is not applicable (since introspection-p is not set!")))
  (when (eq macro-name :default)
    (let* ((class (retrieve-class-from-specifier class-specifier))
           (class-name (class-name class)))
      (setf macro-name (intern (concatenate 'string "LET-" (string class-name) "-SLOT-READERS")))))
  `(define-slot-access-macro ,class-specifier let-slot-readers ,macro-name
     :introspection-p ,introspection-p
     :include-inherited-slots-p ,include-inherited-slots-p
     :access-selector-fn ,(when introspection-p 'slot-readers)
     :use-slot-names-as-keys-p ,use-slot-names-as-keys-p
     :slot-mapping ,slot-keys-and-readers
     :excluded-slots ,excluded-slots
     :excluded-accesses ,excluded-readers))

(defmacro define-with-slot-values (class-specifier &key
                                                     (macro-name :default)
                                                     (introspection-p t)
                                                     (include-inherited-slots-p t)
                                                     excluded-slots
                                                     (slot-keys-and-names nil))
  "Defines a WITH-XYZ-SLOT-VALUES macro for class specified with `class-specifier`.
The generated macro's name depends on the argument `macro-name`. :DEFAULT means it will be determined
based on the class name (e.g. WITH-RGB-SLOT-VALUES), otherwise, the value supplied by the user is
used.
The slot access will either be determined via introspection, or specified by the `slot-keys-and-names`
argument.
Each element in `slot-keys-and-names` should be a list in the form (key val). `key` specifies the
keyword argument to use in the generated macro, and `val` must match the corresponding slot's name.
The `include-inherited-slots-p` specifies whether to include all inherited slots, or only the slots
defined for the specified class.
The argument `excluded-slots` could be specified along with the `introspection-p` option to exclude some
slots from the generated macro.
The generated macro will have an argument to add an instance type check (`ensure-type-p`). NIL means the
macro invocation will not fail if called on instances of other classes, that happen to have identical
accessors. Otherwise, a CHECK-TYPE form is included.
Example usage (assuming an RGB class is defined with slot names `red`, `green`, `blue`):
  (define-with-slot-values rgb :introspection-p nil
                               :slot-keys-and-names ((r red) (g green) (b blue)))
This would define a `with-rgb-slot-values` macro that can be used as follows:
  (with-rgb-slot-values my-color (:r rr :g gg :b bb)
     (setf rr 100 gg 120 bb 140))"
  (when (eq macro-name :default)
    (let* ((class (retrieve-class-from-specifier class-specifier))
           (class-name (class-name class)))
      (setf macro-name (intern (concatenate 'string "WITH-" (string class-name) "-SLOT-VALUES")))))
  `(define-slot-access-macro ,class-specifier with-slots ,macro-name
     :introspection-p ,introspection-p
     :include-inherited-slots-p ,include-inherited-slots-p
     :access-selector-fn ,(when introspection-p 'slot-name)
     :slot-mapping ,slot-keys-and-names
     :excluded-slots ,excluded-slots))

;; may consider changing name to with-xyz-accessors
(defmacro define-with-slot-accessors (class-specifier &key
                                                        (macro-name :default)
                                                        (introspection-p t)
                                                        (use-slot-names-as-keys-p nil)
                                                        (include-inherited-slots-p t)
                                                        excluded-slots
                                                        excluded-accessors
                                                        (slot-keys-and-accessors nil))
  "Defines a WITH-XYZ-SLOT-ACCESSORS macro for class specified with `class-specifier`.
The generated macro's name depends on the argument `macro-name`. :DEFAULT means it will be determined
based on the class name (e.g. WITH-RGB-SLOT-ACCESSORS), otherwise, the value supplied by the user is
used.
The slot access will either be determined via introspection, or specified by the
`slot-keys-and-accessors` argument.
The `use-slot-names-as-keys-p` specifies whether to use the slot names as keys in the generated macro's
keyword arguments. If not set (default), the accessor names are used instead.
Each element in `slot-keys-and-accessors` should be a list in the form (key val). `key` specifies the
keyword argument to use in the generated macro, and `val` must match the corresponding slot's accessor.
The `include-inherited-slots-p` specifies whether to include all inherited slots, or only the slots
defined for the specified class.
The arguments `excluded-slots` and `excluded-accessors` could be specified along with the
`introspection-p` option to exclude some slots and/or accessors from the generated macro.
The generated macro will have an argument to add an instance type check (`ensure-type-p`). NIL means the
macro invocation will not fail if called on instances of other classes, that happen to have identical
accessors. Otherwise, a CHECK-TYPE form is included.
Example usage (assuming an RGB class is defined with slot accessors `rgb-red`, `rgb-green`, `rgb-blue`):
  (define-with-slot-accessors rgb :introspection-p nil
                                  :slot-keys-and-accessors ((r rgb-red) (g rgb-green) (b rgb-blue)))
This would define a `with-rgb-slot-accessors` macro that can be used as follows:
  (with-rgb-slot-accessors my-color (:r rr :g gg :b bb)
     (setf rr 100 gg 120 bb 140))"
  (when (eq macro-name :default)
    (let* ((class (retrieve-class-from-specifier class-specifier))
           (class-name (class-name class)))
      (setf macro-name (intern (concatenate 'string "WITH-" (string class-name) "-SLOT-ACCESSORS")))))
  `(define-slot-access-macro ,class-specifier with-accessors ,macro-name
     :introspection-p ,introspection-p
     :include-inherited-slots-p ,include-inherited-slots-p
     :access-selector-fn ,(when introspection-p 'slot-accessors)
     :use-slot-names-as-keys-p ,use-slot-names-as-keys-p
     :slot-mapping ,slot-keys-and-accessors
     :excluded-slots ,excluded-slots
     :excluded-accesses ,excluded-accessors))

;; of less value and possibly confusing - may remove
;; may even be confusing because nothing prevents calling the writer as a reader, if there is a reader
;; with the same name - e.g. defined in the class as :accessor. But reading is not harmful anyway, it
;; just may confuse the code reader (no pun).
(defmacro define-with-slot-writers (class-specifier &key
                                                      (macro-name :default)
                                                      (introspection-p t)
                                                      (use-slot-names-as-keys-p nil)
                                                      (include-inherited-slots-p t)
                                                      excluded-slots
                                                      excluded-writers
                                                      (slot-keys-and-writers nil))
  "Defines a WITH-XYZ-SLOT-WRITERS macro for class specified with `class-specifier`.
The generated macro's name depends on the argument `macro-name`. :DEFAULT means it will be determined
based on the class name (e.g. WITH-RGB-SLOT-WRITERS), otherwise, the value supplied by the user is
used.
The slot access will either be determined via introspection, or specified by the
`slot-keys-and-writers` argument.
The `use-slot-names-as-keys-p` specifies whether to use the slot names as keys in the generated macro's
keyword arguments. If not set (default), the writer names are used instead.
Each element in `slot-keys-and-writers` should be a list in the form (key val). `key` specifies the
keyword argument to use in the generated macro, and `val` must match the corresponding slot's writer.
The `include-inherited-slots-p` specifies whether to include all inherited slots, or only the slots
defined for the specified class.
The arguments `excluded-slots` and `excluded-writers` could be specified along with the `introspection-p`
option to exclude some slots and/or writers from the generated macro.
The generated macro will have an argument to add an instance type check (`ensure-type-p`). NIL means the
macro invocation will not fail if called on instances of other classes, that happen to have identical
accessors. Otherwise, a CHECK-TYPE form is included.
Example usage (assuming an RGB class is defined with slot writers `rgb-red`, `rgb-green`, `rgb-blue`):
  (define-with-slot-writers rgb :introspection-p nil
                                :slot-keys-and-writers ((r rgb-red) (g rgb-green) (b rgb-blue)))
This would define a `with-rgb-slot-writers` macro that can be used as follows:
  (with-rgb-slot-writers my-color (:r rr :g gg :b bb)
     (setf rr 100 gg 120 bb 140))"
  (when (eq macro-name :default)
    (let* ((class (retrieve-class-from-specifier class-specifier))
           (class-name (class-name class)))
      (setf macro-name (intern (concatenate 'string "WITH-" (string class-name) "-SLOT-WRITERS")))))
  `(define-slot-access-macro ,class-specifier with-accessors ,macro-name
     :introspection-p ,introspection-p
     :include-inherited-slots-p ,include-inherited-slots-p
     :access-selector-fn ,(when introspection-p 'slot-setf-writers)
     :use-slot-names-as-keys-p ,use-slot-names-as-keys-p
     :slot-mapping ,slot-keys-and-writers
     :excluded-slots ,excluded-slots
     :excluded-accesses ,excluded-writers))
