REPORT zmm_pedidos_atrasados.

TABLES ekko.
SELECT-OPTIONS: s_bukrs FOR ekko-bukrs,
                s_lifnr FOR ekko-lifnr.

CLASS lcl_app DEFINITION.
  PUBLIC SECTION.
    METHODS run.
  PRIVATE SECTION.
    TYPES: BEGIN OF ty_out,
             ebeln    TYPE ekko-ebeln,
             ebelp    TYPE ekpo-ebelp,
             lifnr    TYPE ekko-lifnr,
             name1    TYPE lfa1-name1,
             txz01    TYPE ekpo-txz01,
             eindt    TYPE eket-eindt,
             menge    TYPE eket-menge,
             wemng    TYPE eket-wemng,
             pendente TYPE eket-menge,
             dias     TYPE i,
           END OF ty_out.
    DATA mt_out TYPE STANDARD TABLE OF ty_out.
    METHODS on_click FOR EVENT link_click OF cl_salv_events_table
      IMPORTING row.
ENDCLASS.

CLASS lcl_app IMPLEMENTATION.
  METHOD run.
    SELECT k~ebeln, p~ebelp, k~lifnr, f~name1, p~txz01,
           t~eindt, t~menge, t~wemng
      FROM ekko AS k
      INNER JOIN ekpo AS p ON p~ebeln = k~ebeln
      INNER JOIN eket AS t ON t~ebeln = p~ebeln
                          AND t~ebelp = p~ebelp
      LEFT OUTER JOIN lfa1 AS f ON f~lifnr = k~lifnr
      WHERE k~bstyp = 'F'
        AND k~bukrs IN @s_bukrs
        AND k~lifnr IN @s_lifnr
        AND p~loekz = @space
        AND p~elikz = @space
        AND t~eindt < @sy-datum
        AND t~wemng < t~menge
      INTO CORRESPONDING FIELDS OF TABLE @mt_out.

    IF mt_out IS INITIAL.
      MESSAGE 'Nenhum pedido atrasado' TYPE 'S'.
      RETURN.
    ENDIF.

    LOOP AT mt_out ASSIGNING FIELD-SYMBOL(<fs>).
      <fs>-pendente = <fs>-menge - <fs>-wemng.
      <fs>-dias     = sy-datum - <fs>-eindt.
    ENDLOOP.
    SORT mt_out BY dias DESCENDING.

    TRY.
        cl_salv_table=>factory( IMPORTING r_salv_table = DATA(lo_alv)
                                CHANGING  t_table      = mt_out ).
        lo_alv->get_functions( )->set_all( ).
        DATA(lo_cols) = lo_alv->get_columns( ).
        lo_cols->set_optimize( ).
        lo_cols->get_column( 'PENDENTE' )->set_short_text( 'Pendente' ).
        lo_cols->get_column( 'DIAS' )->set_short_text( 'Dias atr.' ).
        CAST cl_salv_column_table( lo_cols->get_column( 'EBELN' )
          )->set_cell_type( if_salv_c_cell_type=>hotspot ).
        SET HANDLER on_click FOR lo_alv->get_event( ).
        lo_alv->display( ).
      CATCH cx_salv_msg cx_salv_not_found INTO DATA(lx).
        MESSAGE lx->get_text( ) TYPE 'E'.
    ENDTRY.
  ENDMETHOD.

  METHOD on_click.
    READ TABLE mt_out INTO DATA(ls_out) INDEX row.
    CHECK sy-subrc = 0.
    SET PARAMETER ID 'BES' FIELD ls_out-ebeln.
    CALL TRANSACTION 'ME23N' WITH AUTHORITY-CHECK.
  ENDMETHOD.
ENDCLASS.

START-OF-SELECTION.
  NEW lcl_app( )->run( ).