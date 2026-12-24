(defsystem "ergo-slot"
  :version "0.0.1"
  :author "John Kirollos <johnkirollos@gmail.com>"
  :license "MIT"
  :depends-on (:closer-mop)
  :components ((:module "src"
                :components
                ((:file "introspection")
                 (:file "ergo-slot"))))
  :description "Ergonomic utilities for CLOS slot access."
  :in-order-to ((test-op (test-op "ergo-slot/tests"))))

(defsystem "ergo-slot/tests"
  :author "John Kirollos <johnkirollos@gmail.com>"
  :license "MIT"
  :depends-on ("ergo-slot"
               "fiveam")
  :components ((:module "tests"
                :components
                ((:file "ergo-slot-tests"))))
  :description "Test system for ergo-slot"
  :perform (test-op (o c) (uiop:symbol-call :fiveam '#:run! (uiop:find-symbol* "ERGO-SLOT"
                                                                               :ergo-slot/tests))))
