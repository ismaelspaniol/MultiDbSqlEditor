unit Test.TableDdlBuilder;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry,
  Domain.DatabaseTypes,
  Domain.TableStructureTypes,
  Domain.TableDdlBuilder;

type
  TTestTableDdlBuilder = class(TTestCase)
  published
    procedure TestQuoteDbIdent;
    procedure TestBuildAddAndDropColumnDDL;
    procedure TestBuildEditColumnDDLFirebird;
    procedure TestBuildCreateIndexDDL;
    procedure TestBuildFirebirdTriggerDDL;
    procedure TestComputedColumnDDL;
    procedure TestResolveExceptionDependencyKind;
    procedure TestBuildCreateTableStatementsFirebird;
    procedure TestBuildCreateTableStatementsPostgres;
    procedure TestBuildCreateTableStatementsMariaDb;
  end;

implementation

procedure TTestTableDdlBuilder.TestQuoteDbIdent;
begin
  AssertEquals('CLIENTES', QuoteDbIdent(dtFirebird, 'CLIENTES'));
  AssertEquals('"Clientes"', QuoteDbIdent(dtFirebird, 'Clientes'));
  AssertEquals('"clientes"', QuoteDbIdent(dtPostgreSQL, 'clientes'));
  AssertEquals('`clientes`', QuoteDbIdent(dtMariaDB, 'clientes'));
end;

procedure TTestTableDdlBuilder.TestBuildAddAndDropColumnDDL;
begin
  AssertEquals(
    'ALTER TABLE CLIENTES ADD ATIVO SMALLINT DEFAULT 1 NOT NULL',
    BuildAddColumnDDL(dtFirebird, 'CLIENTES', 'ATIVO', 'SMALLINT', 'DEFAULT 1', True)
  );
  AssertEquals(
    'ALTER TABLE "clientes" DROP "ativo"',
    BuildDropColumnDDL(dtPostgreSQL, 'clientes', 'ativo')
  );
end;

procedure TTestTableDdlBuilder.TestBuildEditColumnDDLFirebird;
var
  OldCol: TTableColumnInfo;
  Stmts: TStringList;
begin
  OldCol := Default(TTableColumnInfo);
  OldCol.ColumnName := 'NOME';
  OldCol.DataType := 'VARCHAR(50)';
  OldCol.DefaultValue := '';
  OldCol.NotNull := False;

  Stmts := TStringList.Create;
  try
    BuildEditColumnDDL(dtFirebird, 'CLIENTES', OldCol, 'NOME_RAZAO', 'VARCHAR(100)', '''N/A''', True, False, Stmts);
    AssertEquals(4, Stmts.Count);
    AssertEquals('ALTER TABLE CLIENTES ALTER COLUMN NOME TO NOME_RAZAO', Stmts[0]);
    AssertEquals('ALTER TABLE CLIENTES ALTER COLUMN NOME_RAZAO TYPE VARCHAR(100)', Stmts[1]);
    AssertEquals('ALTER TABLE CLIENTES ALTER COLUMN NOME_RAZAO SET DEFAULT ''N/A''', Stmts[2]);
    AssertEquals('ALTER TABLE CLIENTES ALTER COLUMN NOME_RAZAO SET NOT NULL', Stmts[3]);
  finally
    Stmts.Free;
  end;
end;

procedure TTestTableDdlBuilder.TestBuildCreateIndexDDL;
var
  Cols: TStringList;
begin
  Cols := TStringList.Create;
  try
    Cols.Add('NOME');
    Cols.Add('CODIGO');
    AssertEquals(
      'CREATE UNIQUE DESCENDING INDEX IDX_CLIENTES_NOME ON CLIENTES (NOME, CODIGO)',
      BuildCreateIndexDDL(dtFirebird, 'CLIENTES', 'IDX_CLIENTES_NOME', Cols, True, True)
    );
  finally
    Cols.Free;
  end;
end;

procedure TTestTableDdlBuilder.TestBuildFirebirdTriggerDDL;
var
  DDL: string;
begin
  DDL := BuildFirebirdTriggerDDL('CLIENTES', 'TRG_CLI_BI', 'BEFORE', True, False, False, True, 0, 'BEGIN NEW.ID = 1; END');
  AssertTrue(Pos('CREATE OR ALTER TRIGGER TRG_CLI_BI FOR CLIENTES', DDL) > 0);
  AssertTrue(Pos('ACTIVE BEFORE INSERT POSITION 0', DDL) > 0);
  AssertTrue(Pos('AS' + LineEnding + 'BEGIN NEW.ID = 1; END', DDL) > 0);
end;

procedure TTestTableDdlBuilder.TestComputedColumnDDL;
begin
  AssertEquals(
    '(DOMINGOS + FERIADOS + COALESCE(SABADOS,0))',
    FormatComputedExpression('(DOMINGOS + FERIADOS + COALESCE(SABADOS,0))')
  );
  AssertEquals(
    '(A + B)',
    FormatComputedExpression('A + B')
  );
  AssertEquals(
    '((A + B) + (C + D))',
    FormatComputedExpression('(A + B) + (C + D)')
  );
  AssertEquals(
    '(''(x)'' || NOME)',
    FormatComputedExpression('''(x)'' || NOME')
  );

  AssertEquals(
    'ALTER TABLE DOMINGOS_FERIADOS ADD DIAS_REPOUSO COMPUTED BY (DOMINGOS + FERIADOS)',
    BuildAddComputedColumnDDL(dtFirebird, 'DOMINGOS_FERIADOS', 'DIAS_REPOUSO', 'INTEGER', '(DOMINGOS + FERIADOS)')
  );
  AssertEquals(
    'ALTER TABLE DOMINGOS_FERIADOS ALTER COLUMN DIAS_REPOUSO COMPUTED BY (DOMINGOS + FERIADOS + COALESCE(SABADOS,0))',
    BuildAlterComputedColumnDDL(
      dtFirebird,
      'DOMINGOS_FERIADOS',
      'DIAS_REPOUSO',
      'INTEGER',
      '(DOMINGOS + FERIADOS + COALESCE(SABADOS,0))'
    )
  );
  AssertEquals(
    'ALTER TABLE "t" DROP "c";' + LineEnding +
    'ALTER TABLE "t" ADD "c" integer GENERATED ALWAYS AS (a + b) STORED',
    BuildAlterComputedColumnDDL(dtPostgreSQL, 't', 'c', 'integer', 'a + b')
  );
end;

procedure TTestTableDdlBuilder.TestResolveExceptionDependencyKind;
var
  Kind: TSchemaObjectKind;
begin
  AssertEquals('Exceptions', SchemaObjectKindToStr(sokExceptions));
  AssertEquals('EXCEPTION', DecodeFirebirdDependencyType(7));
  AssertTrue(TryResolveDependencyObjectKind(dtFirebird, 'EXCEPTION', Kind));
  AssertEquals(Ord(sokExceptions), Ord(Kind));
end;

procedure TTestTableDdlBuilder.TestBuildCreateTableStatementsFirebird;
var
  Struct: TTableStructure;
  AutoInc: TNewTableAutoIncOptions;
  Stmts: TStringList;
  Preview: string;
begin
  Struct := TTableStructure.Create;
  Stmts := TStringList.Create;
  try
    Struct.TableName := 'CLIENTES';
    Struct.PrimaryKeyName := 'PK_CLIENTES';
    Struct.PrimaryKeyColumns := 'ID';
    SetLength(Struct.Columns, 2);
    Struct.Columns[0] := Default(TTableColumnInfo);
    Struct.Columns[0].ColumnName := 'ID';
    Struct.Columns[0].DataType := 'INTEGER';
    Struct.Columns[0].NotNull := True;
    Struct.Columns[0].IsPrimaryKey := True;
    Struct.Columns[1] := Default(TTableColumnInfo);
    Struct.Columns[1].ColumnName := 'NOME';
    Struct.Columns[1].DataType := 'VARCHAR(100)';
    Struct.Columns[1].NotNull := True;

    AutoInc := Default(TNewTableAutoIncOptions);
    AutoInc.PrimaryKeyColumn := 'ID';
    AutoInc.CreateGenerator := True;
    AutoInc.GeneratorName := 'GEN_CLIENTES_ID';
    AutoInc.GeneratorInitialValue := 10;
    AutoInc.CreateTrigger := True;
    AutoInc.TriggerName := 'CLIENTES_BI';

    BuildCreateTableStatements(dtFirebird, Struct, AutoInc, Stmts);
    AssertEquals(4, Stmts.Count);
    AssertTrue(Pos('CREATE TABLE CLIENTES', Stmts[0]) = 1);
    AssertTrue(Pos('CONSTRAINT PK_CLIENTES PRIMARY KEY (ID)', Stmts[0]) > 0);
    AssertEquals('CREATE GENERATOR GEN_CLIENTES_ID', Stmts[1]);
    AssertEquals('SET GENERATOR GEN_CLIENTES_ID TO 10', Stmts[2]);
    AssertTrue(Pos('CREATE OR ALTER TRIGGER CLIENTES_BI FOR CLIENTES', Stmts[3]) = 1);
    AssertTrue(Pos('NEW.ID = GEN_ID(GEN_CLIENTES_ID, 1);', Stmts[3]) > 0);

    Preview := FormatCreateTablePreviewScript(dtFirebird, Stmts);
    AssertTrue(Pos('SET TERM ^ ;', Preview) > 0);
  finally
    Stmts.Free;
    Struct.Free;
  end;
end;

procedure TTestTableDdlBuilder.TestBuildCreateTableStatementsPostgres;
var
  Struct: TTableStructure;
  AutoInc: TNewTableAutoIncOptions;
  Stmts: TStringList;
begin
  Struct := TTableStructure.Create;
  Stmts := TStringList.Create;
  try
    Struct.TableName := 'clientes';
    Struct.PrimaryKeyName := 'pk_clientes';
    Struct.PrimaryKeyColumns := 'id';
    SetLength(Struct.Columns, 2);
    Struct.Columns[0] := Default(TTableColumnInfo);
    Struct.Columns[0].ColumnName := 'id';
    Struct.Columns[0].DataType := 'integer';
    Struct.Columns[0].NotNull := True;
    Struct.Columns[0].IsPrimaryKey := True;
    Struct.Columns[1] := Default(TTableColumnInfo);
    Struct.Columns[1].ColumnName := 'nome';
    Struct.Columns[1].DataType := 'varchar(100)';

    AutoInc := Default(TNewTableAutoIncOptions);
    AutoInc.PrimaryKeyColumn := 'id';
    AutoInc.CreateGenerator := True;
    AutoInc.GeneratorName := 'seq_clientes_id';
    AutoInc.GeneratorInitialValue := 1;
    AutoInc.CreateTrigger := True;
    AutoInc.TriggerName := 'trg_clientes_bi';
    AutoInc.TriggerFunctionName := 'fn_trg_clientes_bi';

    BuildCreateTableStatements(dtPostgreSQL, Struct, AutoInc, Stmts);
    AssertEquals(4, Stmts.Count);
    AssertTrue(Pos('CREATE TABLE "clientes"', Stmts[0]) = 1);
    AssertEquals('CREATE SEQUENCE "seq_clientes_id" START WITH 1', Stmts[1]);
    AssertTrue(Pos('CREATE OR REPLACE FUNCTION "fn_trg_clientes_bi"()', Stmts[2]) = 1);
    AssertTrue(Pos('nextval(''"seq_clientes_id"'')', Stmts[2]) > 0);
    AssertTrue(Pos('CREATE TRIGGER "trg_clientes_bi"', Stmts[3]) = 1);
    AssertTrue(Pos('EXECUTE FUNCTION "fn_trg_clientes_bi"()', Stmts[3]) > 0);
  finally
    Stmts.Free;
    Struct.Free;
  end;
end;

procedure TTestTableDdlBuilder.TestBuildCreateTableStatementsMariaDb;
var
  Struct: TTableStructure;
  AutoInc: TNewTableAutoIncOptions;
  Stmts: TStringList;
begin
  Struct := TTableStructure.Create;
  Stmts := TStringList.Create;
  try
    Struct.TableName := 'clientes';
    Struct.PrimaryKeyColumns := 'id';
    SetLength(Struct.Columns, 1);
    Struct.Columns[0] := Default(TTableColumnInfo);
    Struct.Columns[0].ColumnName := 'id';
    Struct.Columns[0].DataType := 'INT';
    Struct.Columns[0].NotNull := True;
    Struct.Columns[0].IsPrimaryKey := True;

    { Modo 1: AUTO_INCREMENT nativo }
    AutoInc := Default(TNewTableAutoIncOptions);
    AutoInc.PrimaryKeyColumn := 'id';
    AutoInc.UseAutoIncrement := True;
    BuildCreateTableStatements(dtMariaDB, Struct, AutoInc, Stmts);
    AssertEquals(1, Stmts.Count);
    AssertTrue(Pos('`id` INT NOT NULL AUTO_INCREMENT', Stmts[0]) > 0);

    { Modo 2: Sequence + Trigger }
    AutoInc := Default(TNewTableAutoIncOptions);
    AutoInc.PrimaryKeyColumn := 'id';
    AutoInc.CreateGenerator := True;
    AutoInc.GeneratorName := 'seq_clientes_id';
    AutoInc.GeneratorInitialValue := 1;
    AutoInc.CreateTrigger := True;
    AutoInc.TriggerName := 'trg_clientes_bi';
    BuildCreateTableStatements(dtMariaDB, Struct, AutoInc, Stmts);
    AssertEquals(3, Stmts.Count);
    AssertEquals('CREATE SEQUENCE `seq_clientes_id` START WITH 1 INCREMENT BY 1', Stmts[1]);
    AssertTrue(Pos('CREATE TRIGGER `trg_clientes_bi`', Stmts[2]) = 1);
    AssertTrue(Pos('NEXT VALUE FOR `seq_clientes_id`', Stmts[2]) > 0);
  finally
    Stmts.Free;
    Struct.Free;
  end;
end;

initialization
  RegisterTest(TTestTableDdlBuilder);

end.
