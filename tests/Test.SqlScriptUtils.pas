unit Test.SqlScriptUtils;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry,
  Domain.DatabaseTypes,
  Domain.ScriptExecutionTypes,
  Domain.SqlScriptUtils,
  Application.ScriptExecutorUseCase;

type
  TTestSqlScriptUtils = class(TTestCase)
  published
    procedure TestSplitBasicStatements;
    procedure TestSplitFirebirdSetTerm;
    procedure TestSplitPostgresDollarQuote;
    procedure TestNormalizeCodeText;
    procedure TestFirebirdProcedureWithoutSetTerm;
    procedure TestFirebirdMultiplePsqlAndSqlWithoutSetTerm;
    procedure TestFirebirdAlterTriggerAndExternalWithoutSetTerm;
    procedure TestFirebirdSubRoutineInDeclareWithoutSetTerm;
  end;

implementation

procedure TTestSqlScriptUtils.TestSplitBasicStatements;
var
  List: TStringList;
begin
  List := TStringList.Create;
  try
    SplitSqlScriptStatements(
      'SELECT ''a;b'' FROM RDB$DATABASE; -- comentario' + LineEnding +
      '/* bloco ; */' + LineEnding +
      'INSERT INTO T (X) VALUES (1);',
      dtFirebird,
      List
    );
    AssertEquals(2, List.Count);
    AssertEquals('SELECT ''a;b'' FROM RDB$DATABASE', List[0]);
    AssertEquals('INSERT INTO T (X) VALUES (1)', List[1]);
  finally
    List.Free;
  end;
end;

procedure TTestSqlScriptUtils.TestSplitFirebirdSetTerm;
var
  List: TStringList;
begin
  List := TStringList.Create;
  try
    SplitSqlScriptStatements(
      'SET TERM ^ ;' + LineEnding +
      'CREATE PROCEDURE P_TEST AS BEGIN SELECT 1 FROM RDB$DATABASE; END^' + LineEnding +
      'SET TERM ; ^' + LineEnding +
      'SELECT 2 FROM RDB$DATABASE;',
      dtFirebird,
      List
    );
    AssertEquals(2, List.Count);
    AssertTrue(Pos('CREATE PROCEDURE P_TEST', List[0]) = 1);
    AssertEquals('SELECT 2 FROM RDB$DATABASE', List[1]);
  finally
    List.Free;
  end;
end;

procedure TTestSqlScriptUtils.TestSplitPostgresDollarQuote;
var
  List: TStringList;
begin
  List := TStringList.Create;
  try
    SplitSqlScriptStatements(
      'CREATE FUNCTION f() RETURNS int AS $$ BEGIN RETURN 1; END; $$ LANGUAGE plpgsql;' + LineEnding +
      'SELECT 1;',
      dtPostgreSQL,
      List
    );
    AssertEquals(2, List.Count);
    AssertTrue(Pos('CREATE FUNCTION f()', List[0]) = 1);
    AssertEquals('SELECT 1', List[1]);
  finally
    List.Free;
  end;
end;

procedure TTestSqlScriptUtils.TestNormalizeCodeText;
begin
  AssertEquals('SELECT 1 FROM T', NormalizeCodeText('  SELECT   1' + LineEnding + '  FROM   T ; ', True));
end;

procedure TTestSqlScriptUtils.TestFirebirdProcedureWithoutSetTerm;
var
  Script: string;
  List: TStringList;
  Parsed: TParsedScriptStatementArray;
begin
  Script :=
    'CREATE OR ALTER PROCEDURE SP_FATUR_BAIXA_NFC_AUT (' + LineEnding +
    '  PE_ID_NFE INTEGER' + LineEnding +
    ')' + LineEnding +
    'AS' + LineEnding +
    'declare variable VLR_DOC numeric(15,2);' + LineEnding +
    'declare variable ID_EMPRESA integer;' + LineEnding +
    'BEGIN' + LineEnding +
    '  /* comentario */' + LineEnding +
    '  SELECT NFE.VALOR_LIQUIDO_FATURA,' + LineEnding +
    '         CASE' + LineEnding +
    '           WHEN 1 = 1 THEN CURRENT_DATE' + LineEnding +
    '           ELSE CAST(NFE.DATA_EMISSAO AS DATE)' + LineEnding +
    '         END AS DATA_EMISSAO' + LineEnding +
    '    FROM NFE' + LineEnding +
    '    LEFT JOIN VENDAS V ON V.ID_VENDA = NFE.ID_NFE' + LineEnding +
    '   WHERE NFE.ID_NFE = :PE_ID_NFE' + LineEnding +
    '    INTO :VLR_DOC, :ID_EMPRESA;' + LineEnding +
    '  IF (COALESCE(:VLR_DOC, 0) > 0) THEN' + LineEnding +
    '  BEGIN' + LineEnding +
    '    FOR SELECT 1 FROM RDB$DATABASE INTO :ID_EMPRESA DO' + LineEnding +
    '    BEGIN' + LineEnding +
    '      UPDATE NFE SET VALOR_LIQUIDO_FATURA = 0 WHERE ID_NFE = :PE_ID_NFE;' + LineEnding +
    '    END' + LineEnding +
    '  END' + LineEnding +
    'END';

  List := TStringList.Create;
  try
    SplitSqlScriptStatements(Script, dtFirebird, List);
    AssertEquals(1, List.Count);
    AssertTrue(Pos('CREATE OR ALTER PROCEDURE SP_FATUR_BAIXA_NFC_AUT', List[0]) = 1);
    AssertTrue(Pos('UPDATE NFE SET VALOR_LIQUIDO_FATURA = 0', List[0]) > 0);
  finally
    List.Free;
  end;

  Parsed := ParseSqlScriptWithLines(Script, dtFirebird, 'Editor', '', False, 0);
  AssertEquals(1, Length(Parsed));
  AssertEquals(1, Parsed[0].StartLine);
  AssertTrue(Parsed[0].Kind = sskSql);
  AssertTrue(Pos('CREATE OR ALTER PROCEDURE SP_FATUR_BAIXA_NFC_AUT', Parsed[0].SqlText) = 1);
end;

procedure TTestSqlScriptUtils.TestFirebirdMultiplePsqlAndSqlWithoutSetTerm;
var
  Script: string;
  Parsed: TParsedScriptStatementArray;
begin
  Script :=
    'CREATE OR ALTER PROCEDURE P1 AS' + LineEnding +
    'DECLARE VARIABLE X INTEGER;' + LineEnding +
    'BEGIN' + LineEnding +
    '  X = 1;' + LineEnding +
    'END;' + LineEnding +
    'GRANT EXECUTE ON PROCEDURE P1 TO PUBLIC;' + LineEnding +
    'CREATE OR ALTER TRIGGER TRG_1 FOR T1 ACTIVE BEFORE INSERT POSITION 0 AS' + LineEnding +
    'BEGIN' + LineEnding +
    '  NEW.ID = 1;' + LineEnding +
    'END' + LineEnding +
    'EXECUTE BLOCK AS' + LineEnding +
    'BEGIN' + LineEnding +
    '  DELETE FROM T1;' + LineEnding +
    'END' + LineEnding +
    'COMMIT;';

  Parsed := ParseSqlScriptWithLines(Script, dtFirebird, 'Editor', '', False, 0);
  AssertEquals(5, Length(Parsed));
  AssertTrue(Parsed[0].Kind = sskSql);
  AssertTrue(Pos('CREATE OR ALTER PROCEDURE P1', Parsed[0].SqlText) = 1);
  AssertTrue(Parsed[1].Kind = sskSql);
  AssertEquals('GRANT EXECUTE ON PROCEDURE P1 TO PUBLIC', Parsed[1].SqlText);
  AssertTrue(Parsed[2].Kind = sskSql);
  AssertTrue(Pos('CREATE OR ALTER TRIGGER TRG_1', Parsed[2].SqlText) = 1);
  AssertTrue(Parsed[3].Kind = sskSql);
  AssertTrue(Pos('EXECUTE BLOCK', Parsed[3].SqlText) = 1);
  AssertTrue(Parsed[4].Kind = sskCommit);
end;

procedure TTestSqlScriptUtils.TestFirebirdAlterTriggerAndExternalWithoutSetTerm;
var
  Script: string;
  Parsed: TParsedScriptStatementArray;
begin
  Script :=
    'ALTER TRIGGER TRG_1 INACTIVE;' + LineEnding +
    'CREATE PROCEDURE P_EXT AS EXTERNAL NAME ''u!f'' ENGINE UDR;' + LineEnding +
    'SELECT 1 FROM RDB$DATABASE;';

  Parsed := ParseSqlScriptWithLines(Script, dtFirebird, 'Editor', '', False, 0);
  AssertEquals(3, Length(Parsed));
  AssertEquals('ALTER TRIGGER TRG_1 INACTIVE', Parsed[0].SqlText);
  AssertEquals('CREATE PROCEDURE P_EXT AS EXTERNAL NAME ''u!f'' ENGINE UDR', Parsed[1].SqlText);
  AssertEquals('SELECT 1 FROM RDB$DATABASE', Parsed[2].SqlText);
end;

procedure TTestSqlScriptUtils.TestFirebirdSubRoutineInDeclareWithoutSetTerm;
var
  Script: string;
  Parsed: TParsedScriptStatementArray;
begin
  Script :=
    'CREATE OR ALTER PROCEDURE P_SUB AS' + LineEnding +
    'DECLARE FUNCTION F(A INT) RETURNS INT AS' + LineEnding +
    'BEGIN' + LineEnding +
    '  RETURN A + 1;' + LineEnding +
    'END' + LineEnding +
    'DECLARE VARIABLE X INT;' + LineEnding +
    'BEGIN' + LineEnding +
    '  X = F(1);' + LineEnding +
    'END';

  Parsed := ParseSqlScriptWithLines(Script, dtFirebird, 'Editor', '', False, 0);
  AssertEquals(1, Length(Parsed));
  AssertTrue(Pos('X = F(1);', Parsed[0].SqlText) > 0);
end;

initialization
  RegisterTest(TTestSqlScriptUtils);

end.
