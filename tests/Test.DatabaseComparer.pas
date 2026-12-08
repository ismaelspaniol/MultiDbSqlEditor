unit Test.DatabaseComparer;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry,
  Domain.DatabaseTypes,
  Domain.TableStructureTypes,
  Domain.DatabaseCompareTypes,
  Application.DatabaseComparerUseCase;

type
  TTestDatabaseComparer = class(TTestCase)
  private
    function MakeCol(
      const AName, AType: string;
      const APos: Integer;
      const AIsComputed: Boolean = False;
      const AComputedSource: string = ''
    ): TTableColumnInfo;
  published
    procedure TestFirebirdAlterComputedColumnInPlace;
    procedure TestFirebirdNewRegularColumnEmittedBeforeComputedColumn;
    procedure TestFirebirdMissingComputedColumnNoDoubleParens;
    procedure TestFirebirdRegularToComputedConversionUsesDropAdd;
    procedure TestFirebirdMissingExceptionEmittedBeforeTrigger;
    procedure TestFirebirdDifferentExceptionMessageAndLineEndings;
    procedure TestFirebirdExtraExceptionDropEmittedAfterTriggers;
    procedure TestFirebirdExceptionsOptionDisabled;
    procedure TestBuildCombinedScriptTracksItemLineRanges;
  end;

implementation

function TTestDatabaseComparer.MakeCol(
  const AName, AType: string;
  const APos: Integer;
  const AIsComputed: Boolean;
  const AComputedSource: string
): TTableColumnInfo;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.ColumnName := AName;
  Result.DataType := AType;
  Result.Position := APos;
  Result.IsComputed := AIsComputed;
  Result.ComputedSource := AComputedSource;
end;

procedure TTestDatabaseComparer.TestFirebirdAlterComputedColumnInPlace;
var
  SrcSnap, TgtSnap: TDatabaseSchemaSnapshot;
  SrcTbl, TgtTbl: TTableStructure;
  Opts: TCompareOptions;
  Res: TCompareResult;
  IsFb25: Boolean;
begin
  Opts := DefaultCompareOptions;
  for IsFb25 := False to True do
  begin
    SrcSnap := TDatabaseSchemaSnapshot.Create;
    TgtSnap := TDatabaseSchemaSnapshot.Create;
    try
      SrcTbl := SrcSnap.FindOrAddTable('DOMINGOS_FERIADOS');
      SetLength(SrcTbl.Columns, 1);
      SrcTbl.Columns[0] := MakeCol(
        'DIAS_REPOUSO', 'INTEGER', 1, True, '(DOMINGOS + FERIADOS + COALESCE(SABADOS,0))'
      );

      TgtTbl := TgtSnap.FindOrAddTable('DOMINGOS_FERIADOS');
      SetLength(TgtTbl.Columns, 1);
      TgtTbl.Columns[0] := MakeCol(
        'DIAS_REPOUSO', 'INTEGER', 1, True, '(DOMINGOS + FERIADOS)'
      );

      Res := CompareSnapshots(dtFirebird, IsFb25, SrcSnap, TgtSnap, Opts);
      try
        AssertEquals(1, Length(Res.Items));
        AssertEquals(
          'ALTER TABLE DOMINGOS_FERIADOS ALTER COLUMN DIAS_REPOUSO COMPUTED BY (DOMINGOS + FERIADOS + COALESCE(SABADOS,0))',
          Res.Items[0].UpdateSQL
        );
        AssertEquals(0, Pos('DROP', UpperCase(Res.Items[0].UpdateSQL)));
      finally
        Res.Free;
      end;
    finally
      TgtSnap.Free;
      SrcSnap.Free;
    end;
  end;
end;

procedure TTestDatabaseComparer.TestFirebirdNewRegularColumnEmittedBeforeComputedColumn;
var
  SrcSnap, TgtSnap: TDatabaseSchemaSnapshot;
  SrcTbl, TgtTbl: TTableStructure;
  Opts: TCompareOptions;
  Res: TCompareResult;
begin
  Opts := DefaultCompareOptions;
  SrcSnap := TDatabaseSchemaSnapshot.Create;
  TgtSnap := TDatabaseSchemaSnapshot.Create;
  try
    SrcTbl := SrcSnap.FindOrAddTable('DOMINGOS_FERIADOS');
    SetLength(SrcTbl.Columns, 2);
    SrcTbl.Columns[0] := MakeCol(
      'DIAS_REPOUSO', 'INTEGER', 1, True, '(DOMINGOS + FERIADOS + COALESCE(SABADOS,0))'
    );
    SrcTbl.Columns[1] := MakeCol('SABADOS', 'INTEGER', 2, False, '');

    TgtTbl := TgtSnap.FindOrAddTable('DOMINGOS_FERIADOS');
    SetLength(TgtTbl.Columns, 1);
    TgtTbl.Columns[0] := MakeCol(
      'DIAS_REPOUSO', 'INTEGER', 1, True, '(DOMINGOS + FERIADOS)'
    );

    Res := CompareSnapshots(dtFirebird, False, SrcSnap, TgtSnap, Opts);
    try
      AssertEquals(2, Length(Res.Items));
      AssertTrue(Pos('ADD SABADOS', Res.Items[0].UpdateSQL) > 0);
      AssertEquals(
        'ALTER TABLE DOMINGOS_FERIADOS ALTER COLUMN DIAS_REPOUSO COMPUTED BY (DOMINGOS + FERIADOS + COALESCE(SABADOS,0))',
        Res.Items[1].UpdateSQL
      );
    finally
      Res.Free;
    end;
  finally
    TgtSnap.Free;
    SrcSnap.Free;
  end;
end;

procedure TTestDatabaseComparer.TestFirebirdMissingComputedColumnNoDoubleParens;
var
  SrcSnap, TgtSnap: TDatabaseSchemaSnapshot;
  SrcTbl: TTableStructure;
  Opts: TCompareOptions;
  Res: TCompareResult;
begin
  Opts := DefaultCompareOptions;
  SrcSnap := TDatabaseSchemaSnapshot.Create;
  TgtSnap := TDatabaseSchemaSnapshot.Create;
  try
    SrcTbl := SrcSnap.FindOrAddTable('T');
    SetLength(SrcTbl.Columns, 1);
    SrcTbl.Columns[0] := MakeCol('C', 'INTEGER', 1, True, '(A + B)');
    TgtSnap.FindOrAddTable('T');

    Res := CompareSnapshots(dtFirebird, False, SrcSnap, TgtSnap, Opts);
    try
      AssertEquals(1, Length(Res.Items));
      AssertEquals('ALTER TABLE T ADD C COMPUTED BY (A + B)', Res.Items[0].UpdateSQL);
    finally
      Res.Free;
    end;
  finally
    TgtSnap.Free;
    SrcSnap.Free;
  end;
end;

procedure TTestDatabaseComparer.TestFirebirdRegularToComputedConversionUsesDropAdd;
var
  SrcSnap, TgtSnap: TDatabaseSchemaSnapshot;
  SrcTbl, TgtTbl: TTableStructure;
  Opts: TCompareOptions;
  Res: TCompareResult;
begin
  Opts := DefaultCompareOptions;
  SrcSnap := TDatabaseSchemaSnapshot.Create;
  TgtSnap := TDatabaseSchemaSnapshot.Create;
  try
    SrcTbl := SrcSnap.FindOrAddTable('DOMINGOS_FERIADOS');
    SetLength(SrcTbl.Columns, 1);
    SrcTbl.Columns[0] := MakeCol('DIAS_REPOUSO', 'INTEGER', 1, True, '(DOMINGOS + FERIADOS)');

    TgtTbl := TgtSnap.FindOrAddTable('DOMINGOS_FERIADOS');
    SetLength(TgtTbl.Columns, 1);
    TgtTbl.Columns[0] := MakeCol('DIAS_REPOUSO', 'INTEGER', 1, False, '');

    Res := CompareSnapshots(dtFirebird, False, SrcSnap, TgtSnap, Opts);
    try
      AssertEquals(1, Length(Res.Items));
      AssertEquals(
        'ALTER TABLE DOMINGOS_FERIADOS DROP DIAS_REPOUSO;' + LineEnding +
        'ALTER TABLE DOMINGOS_FERIADOS ADD DIAS_REPOUSO COMPUTED BY (DOMINGOS + FERIADOS)',
        Res.Items[0].UpdateSQL
      );
    finally
      Res.Free;
    end;
  finally
    TgtSnap.Free;
    SrcSnap.Free;
  end;
end;

procedure TTestDatabaseComparer.TestFirebirdMissingExceptionEmittedBeforeTrigger;
var
  SrcSnap, TgtSnap: TDatabaseSchemaSnapshot;
  Opts: TCompareOptions;
  Res: TCompareResult;
  Script: string;
  PosEx, PosTrig: Integer;
begin
  Opts := DefaultCompareOptions;
  SrcSnap := TDatabaseSchemaSnapshot.Create;
  TgtSnap := TDatabaseSchemaSnapshot.Create;
  try
    SrcSnap.AddException('EX_APURACAO_CBS', 'Apuração ''CBS'' inválida');
    SrcSnap.AddTrigger(
      'TR_PCP_PEDIDOS_BIU0',
      'PCP_PEDIDOS',
      'CREATE OR ALTER TRIGGER TR_PCP_PEDIDOS_BIU0 FOR PCP_PEDIDOS' + LineEnding +
      'ACTIVE BEFORE INSERT OR UPDATE POSITION 0' + LineEnding +
      'AS' + LineEnding +
      'BEGIN' + LineEnding +
      '  EXCEPTION EX_APURACAO_CBS;' + LineEnding +
      'END'
    );

    Res := CompareSnapshots(dtFirebird, False, SrcSnap, TgtSnap, Opts);
    try
      AssertEquals(2, Length(Res.Items));
      AssertEquals(Ord(cocException), Ord(Res.Items[0].Category));
      AssertEquals(Ord(cdsMissingInTarget), Ord(Res.Items[0].Status));
      AssertTrue(Res.Items[0].Selected);
      AssertFalse(Res.Items[0].NeedsSetTerm);
      AssertEquals(
        'CREATE OR ALTER EXCEPTION EX_APURACAO_CBS ''Apuração ''''CBS'''' inválida''',
        Res.Items[0].UpdateSQL
      );
      AssertEquals(Ord(cocTrigger), Ord(Res.Items[1].Category));

      Script := Res.BuildCombinedScript(True);
      PosEx := Pos('CREATE OR ALTER EXCEPTION EX_APURACAO_CBS', Script);
      PosTrig := Pos('CREATE OR ALTER TRIGGER TR_PCP_PEDIDOS_BIU0', Script);
      AssertTrue(PosEx > 0);
      AssertTrue(PosTrig > PosEx);
    finally
      Res.Free;
    end;
  finally
    TgtSnap.Free;
    SrcSnap.Free;
  end;
end;

procedure TTestDatabaseComparer.TestFirebirdDifferentExceptionMessageAndLineEndings;
var
  SrcSnap, TgtSnap: TDatabaseSchemaSnapshot;
  Opts: TCompareOptions;
  Res: TCompareResult;
begin
  Opts := DefaultCompareOptions;

  { Caso 1: Mensagem diferente }
  SrcSnap := TDatabaseSchemaSnapshot.Create;
  TgtSnap := TDatabaseSchemaSnapshot.Create;
  try
    SrcSnap.AddException('EX_TESTE', 'Nova mensagem');
    TgtSnap.AddException('EX_TESTE', 'Mensagem antiga');

    Res := CompareSnapshots(dtFirebird, False, SrcSnap, TgtSnap, Opts);
    try
      AssertEquals(1, Length(Res.Items));
      AssertEquals(Ord(cocException), Ord(Res.Items[0].Category));
      AssertEquals(Ord(cdsDifferent), Ord(Res.Items[0].Status));
      AssertTrue(Res.Items[0].Selected);
      AssertEquals('CREATE OR ALTER EXCEPTION EX_TESTE ''Nova mensagem''', Res.Items[0].UpdateSQL);
    finally
      Res.Free;
    end;
  finally
    TgtSnap.Free;
    SrcSnap.Free;
  end;

  { Caso 2: Mesma mensagem diferindo apenas em CRLF vs LF }
  SrcSnap := TDatabaseSchemaSnapshot.Create;
  TgtSnap := TDatabaseSchemaSnapshot.Create;
  try
    SrcSnap.AddException('EX_TESTE', 'Linha 1' + #13#10 + 'Linha 2');
    TgtSnap.AddException('EX_TESTE', 'Linha 1' + #10 + 'Linha 2');

    Res := CompareSnapshots(dtFirebird, False, SrcSnap, TgtSnap, Opts);
    try
      AssertEquals(0, Length(Res.Items));
    finally
      Res.Free;
    end;
  finally
    TgtSnap.Free;
    SrcSnap.Free;
  end;
end;

procedure TTestDatabaseComparer.TestFirebirdExtraExceptionDropEmittedAfterTriggers;
var
  SrcSnap, TgtSnap: TDatabaseSchemaSnapshot;
  Opts: TCompareOptions;
  Res: TCompareResult;
begin
  Opts := DefaultCompareOptions;
  Opts.IncludeDropsForExtraObjects := True;
  SrcSnap := TDatabaseSchemaSnapshot.Create;
  TgtSnap := TDatabaseSchemaSnapshot.Create;
  try
    TgtSnap.AddException('EX_OLD', 'Obsoleta');
    TgtSnap.AddTrigger('TR_OLD', 'TABELA', 'CREATE OR ALTER TRIGGER TR_OLD FOR TABELA ACTIVE BEFORE INSERT POSITION 0 AS BEGIN END');

    Res := CompareSnapshots(dtFirebird, False, SrcSnap, TgtSnap, Opts);
    try
      AssertEquals(2, Length(Res.Items));
      AssertEquals(Ord(cocTrigger), Ord(Res.Items[0].Category));
      AssertEquals(Ord(cdsExtraInTarget), Ord(Res.Items[0].Status));
      AssertEquals('DROP TRIGGER TR_OLD', Res.Items[0].UpdateSQL);

      AssertEquals(Ord(cocException), Ord(Res.Items[1].Category));
      AssertEquals(Ord(cdsExtraInTarget), Ord(Res.Items[1].Status));
      AssertFalse(Res.Items[1].Selected);
      AssertEquals('DROP EXCEPTION EX_OLD', Res.Items[1].UpdateSQL);
    finally
      Res.Free;
    end;
  finally
    TgtSnap.Free;
    SrcSnap.Free;
  end;
end;

procedure TTestDatabaseComparer.TestFirebirdExceptionsOptionDisabled;
var
  SrcSnap, TgtSnap: TDatabaseSchemaSnapshot;
  Opts: TCompareOptions;
  Res: TCompareResult;
begin
  Opts := DefaultCompareOptions;
  Opts.CompareExceptions := False;
  SrcSnap := TDatabaseSchemaSnapshot.Create;
  TgtSnap := TDatabaseSchemaSnapshot.Create;
  try
    SrcSnap.AddException('EX_APURACAO_CBS', 'Erro CBS');
    Res := CompareSnapshots(dtFirebird, False, SrcSnap, TgtSnap, Opts);
    try
      AssertEquals(0, Length(Res.Items));
    finally
      Res.Free;
    end;
  finally
    TgtSnap.Free;
    SrcSnap.Free;
  end;
end;

procedure TTestDatabaseComparer.TestBuildCombinedScriptTracksItemLineRanges;
var
  SrcSnap, TgtSnap: TDatabaseSchemaSnapshot;
  Opts: TCompareOptions;
  Res: TCompareResult;
  Ranges: TCompareScriptLineRangeArray;
  Script: string;
  SL: TStringList;
begin
  Opts := DefaultCompareOptions;
  Opts.IncludeDropsForExtraObjects := True;
  SrcSnap := TDatabaseSchemaSnapshot.Create;
  TgtSnap := TDatabaseSchemaSnapshot.Create;
  SL := TStringList.Create;
  try
    SrcSnap.AddException('EX_NEW', 'Nova exception');
    TgtSnap.AddException('EX_OLD', 'Exception extra');
    SrcSnap.AddTrigger(
      'TR_MULTI',
      'TABELA',
      'CREATE OR ALTER TRIGGER TR_MULTI FOR TABELA' + LineEnding +
      'ACTIVE BEFORE INSERT POSITION 0' + LineEnding +
      'AS' + LineEnding +
      'BEGIN' + LineEnding +
      '  POST_EVENT ''X'';' + LineEnding +
      'END'
    );

    Res := CompareSnapshots(dtFirebird, False, SrcSnap, TgtSnap, Opts);
    try
      AssertEquals(3, Length(Res.Items));
      { Ordem esperada: 0 = EX_NEW (Selected=True), 1 = TR_MULTI (Selected=True), 2 = EX_OLD (Selected=False) }
      AssertTrue(Res.Items[0].Selected);
      AssertTrue(Res.Items[1].Selected);
      AssertFalse(Res.Items[2].Selected);

      Script := Res.BuildCombinedScript(True, Ranges);
      SL.Text := Script;

      AssertEquals(3, Length(Ranges));

      { Item 0: single-line exception }
      AssertTrue(Ranges[0].StartLine >= 1);
      AssertTrue(Ranges[0].EndLine > Ranges[0].StartLine);
      AssertEquals(FormatCompareItemScriptHeader(Res.Items[0]), SL[Ranges[0].StartLine - 1]);
      AssertEquals(';', Copy(SL[Ranges[0].EndLine - 1], Length(SL[Ranges[0].EndLine - 1]), 1));

      { Item 1: multi-line trigger with SET TERM }
      AssertTrue(Ranges[1].StartLine > Ranges[0].EndLine);
      AssertTrue(Ranges[1].EndLine > Ranges[1].StartLine);
      AssertEquals(FormatCompareItemScriptHeader(Res.Items[1]), SL[Ranges[1].StartLine - 1]);
      AssertEquals('SET TERM ; ^', SL[Ranges[1].EndLine - 1]);

      { Item 2: unselected -> not emitted }
      AssertEquals(0, Ranges[2].StartLine);
      AssertEquals(0, Ranges[2].EndLine);
    finally
      Res.Free;
    end;
  finally
    SL.Free;
    TgtSnap.Free;
    SrcSnap.Free;
  end;
end;

initialization
  RegisterTest(TTestDatabaseComparer);

end.
