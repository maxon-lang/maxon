; The compiler names _fltused from every object that uses floating point; nothing reads it. _fltused is another name of the
; symbol here, so that a library's own comes before it.

.data

PUBLIC __maxon_fltused
__maxon_fltused DD 1

ALIAS <_fltused> = <__maxon_fltused>

END
