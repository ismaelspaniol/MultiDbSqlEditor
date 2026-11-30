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

initialization
  RegisterTest(TTestDatabaseComparer);

end.
