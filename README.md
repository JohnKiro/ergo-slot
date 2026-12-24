
# Table of Contents

1.  [Ergo-Slot  - Ergonomics utilities for CLOS Slots.](#org2c0bafc)
    1.  [Installation](#orgc706a2a)
    2.  [Usage](#orgdd07286)
        1.  [Preparations](#org62a7310)
        2.  [Using `LET-SLOT-READERS`](#org663ae9b)
        3.  [Using Specialized Macro Generators (e.g. `define-with-slot-accessors`)](#orgb72c54a)
        4.  [Customizing the Specialized Macro](#orgdc8166d)
    3.  [Running the Test Cases](#org4752cd7)
    4.  [](#orgba31a5d)


<a id="org2c0bafc"></a>

# Ergo-Slot  - Ergonomics utilities for CLOS Slots.

**ERGO-SLOT** is a utility system that provides some ergonomic enhancements to accessing CLOS' slots.

The system provides the following macros:

-   A macro **`LET-SLOT-VALUES`** that has similar form as `WITH-SLOTS`, but that uses local bindings instead of symbol macros. This is to avoid reading the slots each time they are referenced, which might provide a slight performance gain when used in tight loops.
-   A macro **`LET-SLOT-READERS`** that has similar form as `WITH-ACCESSORS`, but that uses local bindings instead of symbol macros. The rationale is the same.
-   A set of macro generators:
    -   **`DEFINE-LET-SLOT-VALUES`**
    -   **`DEFINE-LET-SLOT-READERS`**
    -   **`DEFINE-WITH-SLOT-VALUES`**
    -   **`DEFINE-WITH-SLOT-WRITERS`**
    -   **`DEFINE-WITH-SLOT-ACCESSORS`**

These macros allow defining specialized `LET-...` and `WITH-...` macros for slots, where the actual slots are visible as keyword arguments to assign to them either local bindings or local symbol macros (depending on the macro type). This could arguably be more ergonomic than using the plain versions, as the arguments are validated, and editors typically show expected arguments (e.g. Slime/Sly in Emacs' echo area).


<a id="orgc706a2a"></a>

## Installation

As of now, the system is not available on any package manager. The installation is as usual: download or clone the Github repository, place it where Quicklisp/ASDF could find it, then load it as usual, using either Quicklisp or ASDF:

    (ql:quickload "ergo-slot")

Or

    (asdf:load-system "ergo-slot")


<a id="orgdd07286"></a>

## Usage

Rather than providing detailed description of the usage here, I refer the user to the **docstrings** of the above macros, besides that of the helper macro **`DEFINE-SLOT-ACCESS-MACRO`** (which captures the common code pattern of the above `DEFINE-...` macros). Also the **unit tests** provide extensive examples of use for each macro.

In this area, I'll provide an overview of how the utilities could be handy.


<a id="org62a7310"></a>

### Preparations

First, define the RGB class as follows:

    (defclass rgb ()
      ((r :initarg :r :accessor rgb-red)
       (g :initarg :g :accessor rgb-green)
       (b :initarg :b :accessor rgb-blue)))

Next, create an RGB variable:

    (defparameter sky-blue (make-instance 'rgb :r 135 :g 206 :b 235))

Using the `ergo-slot` package:

    (use-package :ergo-slot)


<a id="org663ae9b"></a>

### Using `LET-SLOT-READERS`

Now the `LET-SLOT-READERS` could be used:

    (let-slot-readers ((r rgb-red) (g rgb-green) (b rgb-blue)) sky-blue
      (format t "Sky in RGB: ~a, ~a, ~a.~%" r g b))

The output:

    Sky in RGB: 135, 206, 235.

Note that setting a new value for any slot in the body of `LET-SLOT-READERS` would affect the local binding only, not the actual slot.


<a id="orgb72c54a"></a>

### Using Specialized Macro Generators (e.g. `define-with-slot-accessors`)

In case we're not content with the generic macros (WITH-SLOTS, WITH-ACCESSORS, LET-SLOT-VALUES or LET-SLOT-READERS), we may define macros that are specialized for specific classes. Let's define a specialized access macro for the same class:

    (define-with-slot-accessors rgb)

This would create the macro with default settings, and then print the following output (including the generated macro's name):

    Generating macro: WITH-RGB-SLOT-ACCESSORS.
    WITH-RGB-SLOT-ACCESSORS

Now using it as follows

    (with-rgb-slot-accessors (:rgb-red r :rgb-green g :rgb-blue b) (sky-blue)
      (format t "Sky in RGB (before): ~a, ~a, ~a.~%" r g b)
      (incf r 10)
      (decf b 10)
      (format t "Sky in RGB (after): ~a, ~a, ~a.~%" r g b))

And the output:

    Sky in RGB (before): 135, 206, 235.
    Sky in RGB (after): 145, 206, 225.
    NIL

<div class="note" id="orgcb3181b">
<p>
Note that <code>DEFINE-WITH-SLOT-ACCESSORS</code> used introspection (via <b>CLOSER-MOP</b>) conveniently in order to determine the slots and hence generate the <code>WITH-RGB-SLOT-ACCESSORS</code> macro with corresponding arguments.
</p>

</div>


<a id="orgdc8166d"></a>

### Customizing the Specialized Macro

Rather than contenting with the default configuration applied by the macro generators, let's do some customization, and this time, let's define a slot reader macro:

    (define-let-slot-readers rgb
      :macro-name let-rgb-readers
      :use-slot-names-as-keys-p t
      :excluded-slots (b))  

The output:

    Generating macro: LET-RGB-READERS.
    WARNING: redefining COMMON-LISP-USER::LET-RGB-READERS in DEFMACRO
    LET-RGB-READERS

Note the following customizations:

-   We specified a custom macro name, rather than the one generated by default.
-   We chose to use the slot names (rather than the reader functions' names) as keys.
-   For whatever reason, we excluded the `b` slot.

Now let's use it:

    (let-rgb-readers (:r r :g g) (sky-blue)
      (format t "Red and green components in sky's color: ~a, ~a.~%" r g))

The output:

    Red and green components in sky's color: 145, 206.
    NIL

<div class="note" id="org4f97933">
<p>
Note that there are a few other possible customizations that are explained in the docstrings and demonstrated in the test cases, these include:
</p>

<ul class="org-ul">
<li>Including/excluding inherited slots</li>
<li>Excluding some slots and/or accessors</li>
<li>Specifying slots and corresponding keywords manually (rather than by introspection)</li>
</ul>

</div>


<a id="org4752cd7"></a>

## Running the Test Cases

To run the test cases, run either:

    (asdf:test-system 'ergo-slot)

or

    (fiveam:run! 'ergo-slot/tests::ergo-slot)


<a id="orgba31a5d"></a>

## TODO 

The following are a few changes/enhancements that are being considered:

-   Allow introspection, even when the arguments are specified manually, for validation (ensuring the manual arguments are valid).
-   Support positional arguments in the generated macros (might be preferable in some cases, for brevity)
-   Some test cases of minor importance could be added (besides of course updating test cases for the above TODOs)

