subroutine read_table(filename, mp_unit, istat)
   implicit none
   character(len=*), intent(in) :: filename
   integer, intent(in) :: mp_unit
   integer, intent(out) :: istat
   open(unit=mp_unit, file=filename, form='unformatted', status='old', access='stream', &
     action='read', iostat=istat &
#ifndef TEMPO_IGNORE_CONVERT_ARG
     , convert='big_endian' &
#endif
   )
end subroutine read_table
