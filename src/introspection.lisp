(uiop:define-package ergo-slot/introspection
  (:use #:cl)
  (:export #:slot-details
           #:slot-name
           #:slot-initargs
           #:slot-readers
           #:slot-writers
           #:slot-setf-writers
           #:slot-accessors
           #:retrieve-class-from-specifier
           #:retrieve-class-slot-details))

(in-package #:ergo-slot/introspection)

;; Utility functions to retrieve slot names, readers and writers.

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defclass slot-details ()
    ((%slot-name
      :reader slot-name
      :type symbol
      :documentation "Slot name.")
     (%class
      :reader slot-class
      :initarg :class
      :type symbol
      :documentation "Class in which the slot is defined.")
     (%slot-initargs
      :reader slot-initargs
      :type list
      :documentation "Slot initargs, defined using one or more :initarg.")
     (%slot-readers
      :reader slot-readers
      :type list
      :documentation "Slot readers, including those defined using :reader and :accessor.")
     (%slot-writers
      :reader slot-writers
      :type list
      :documentation "All writers, including ordinary function names and SETF-able functions.")
     (%slot-setf-writers
      :reader slot-setf-writers
      :type list
      :documentation "Only writers that are SETF functions (i.e. defined as `(setf func)`).")
     (%slot-accessors
      :reader slot-accessors
      :type list))
    (:documentation "Details about name, initarg, readers, and writers for a specific slot. Note that in
general, a slot may have multiple initargs, readers, or writers. For example, when both a reader and an
accessor are defined for a slot, it will have two readers.)"))

  (defmethod initialize-instance :after ((instance slot-details) &key slot-definition)
    (declare (type c2mop:slot-definition slot-definition))
    (with-slots (%slot-name
                 %slot-initargs
                 %slot-readers
                 %slot-writers
                 %slot-setf-writers
                 %slot-accessors)
        instance
      (labels ((extract-slot-setf-writers ()
                 "Retrieve list of SETF writer function names for the slot`. These are ones that are
defined as `(setf func)`."
                 (loop for writer-fn in %slot-writers
                       when (and (consp writer-fn)
                                 (eq (first writer-fn) 'cl:setf))
                         collect (second writer-fn)))
               (extract-slot-accessors ()
                 "Retrieve list of accessor function names for the slot`. An accessor function is one
that is present as a reader as well as a SETF writer."
                 (loop for writer-fn in %slot-setf-writers
                       when (member writer-fn %slot-readers)
                         collect writer-fn)))
        (setf %slot-name (c2mop:slot-definition-name slot-definition)
              %slot-initargs (c2mop:slot-definition-initargs slot-definition)
              %slot-readers (c2mop:slot-definition-readers slot-definition)
              %slot-writers (c2mop:slot-definition-writers slot-definition)
              %slot-setf-writers (extract-slot-setf-writers)
              %slot-accessors (extract-slot-accessors)))))

  (declaim (inline retrieve-class-from-specifier))
  (defun retrieve-class-from-specifier (class-specifier)
    "Retrieve class object given a class specifier, which is either a symbol or the actual class object."
    (etypecase class-specifier
      (class class-specifier)
      (symbol (find-class class-specifier))))

  #+nil
  (defun retrieve-class-slots (class-specifier &key (include-inherited-slots-p t))
    "Retrieve list of slot objects for class specified by the `class-specifier` arg. `class-specifier`
can be either a symbol (class name) or a class object. The `include-inherited-slots-p` flag specifies
whether to include the inherited slots (default), or only the direct ones."
    (let* ((class (retrieve-class-from-specifier class-specifier)))
      ;; classes are normally lazily finalized upon instantiation
      (c2mop:ensure-finalized class)
      (let ((classes (if include-inherited-slots-p
                         (c2mop:class-precedence-list class)
                         (list class))))
        (loop for c in classes
              append (c2mop:class-direct-slots c)))))

  (defun retrieve-class-slot-details (class-specifier &key
                                                        (include-inherited-slots-p t)
                                                        (omit-repeated-slots-p t))
    "Retrieve list of `slot-details` objects for class specified by the `class-specifier` arg.
`class-specifier` can be either a symbol (class name) or a class object. The `include-inherited-slots-p`
flag specifies whether to include the inherited slots (default), or only the direct ones. The
`omit-repeated-slots-p` indicates whether to keep only the slot definitions of highest precedence in
case the slot is repeated, or all instances of that slot."
    (let* ((class (retrieve-class-from-specifier class-specifier)))
      ;; classes are normally lazily finalized upon instantiation
      (c2mop:ensure-finalized class)
      (let ((classes (if include-inherited-slots-p
                         (c2mop:class-precedence-list class)
                         (list class)))
            (result nil))
        (loop for c in classes
              do (loop for slot-def in (c2mop:class-direct-slots c)
                       do (unless (and omit-repeated-slots-p
                                       (position (c2cl:slot-definition-name slot-def) result
                                                 :key #'slot-name))
                            (push (make-instance 'slot-details :slot-definition slot-def :class c)
                                  result))))
        (nreverse result))))

  #+nil
  (defun retrieve-class-slot-details (class-specifier &key (include-inherited-slots-p t))
    "Retrieve list of `slot-details` objects for class specified by the `class-specifier` arg.
`class-specifier` can be either a symbol (class name) or a class object. The `include-inherited-slots-p`
flag specifies whether to include the inherited slots (default), or only the direct ones."
    (let* ((class (retrieve-class-from-specifier class-specifier)))
      ;; classes are normally lazily finalized upon instantiation
      (c2mop:ensure-finalized class)
      (let ((classes (if include-inherited-slots-p
                         (c2mop:class-precedence-list class)
                         (list class))))
        (loop for c in classes
              append (mapcar
                      (lambda (slot-def)
                         (make-instance 'slot-details :slot-definition slot-def :class c))
                      (c2mop:class-direct-slots c))))))
  
  ;; for each class in precedence list:
  ;;  for each slot in class's direct slots:
  ;;      create a slot-details object, based on slot objects and class
  ;;   append slot details list to result
  #+nil
  (defun retrieve-class-slot-details (class-specifier &key (include-inherited-slots-p t))
    "Retrieve list of slot-details objects for class specified by the `class-specifier` arg.
`class-specifier` can be either a symbol (class name) or a class object. The `include-inherited-slots-p`
flag specifies whether to include the inherited slots (default), or only the direct ones.
Note: it is very similar to `retrieve-class-slots`, except that it returns `slot-details` objects."
    (let* ((slots (retrieve-class-slots class-specifier
                                        :include-inherited-slots-p include-inherited-slots-p)))
      (mapcar (lambda (slot-def)
                (make-instance 'slot-details :slot-definition slot-def))
              slots))))
