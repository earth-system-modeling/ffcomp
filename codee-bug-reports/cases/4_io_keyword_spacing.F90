subroutine io(u, f, msg)
   implicit none
   integer :: u
   character(len=*) :: f, msg
   open(unit=u, file=f, status='old')
   open(u, file=f, status='old')
   write(msg, fmt='(a)') 'x'
   write(unit=u, fmt='(a)') 'x'
   write(u, '(a)') 'x'
   read(unit=u, fmt=*) msg
   close(unit=u)
   inquire(unit=u, name=f)
end subroutine io
