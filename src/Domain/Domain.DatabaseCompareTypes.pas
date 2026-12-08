unit Domain.DatabaseCompareTypes;

{$mode objfpc}{$H+}

interface

uses
  Classes,
  SysUtils,
  Domain.DatabaseTypes;

type
  TCompareObjectCategory = (
    cocGenerator,
    cocException,
    cocTable,
    cocColumn,
    cocPrimaryKey,
    cocForeignKey,
    cocIndex,
    cocView,
    cocProcedure,
    cocTrigger
  );

  TCompareDiffStatus = (
    cdsMissingInTarget,
    cdsDifferent,
    cdsExtraInTarget
  );

  TCompareOptions = record
    CompareTablesAndColumns: Boolean;
    CompareConstraints: Boolean;
    CompareIndexes: Boolean;
    CompareGenerators: Boolean;
    CompareExceptions: Boolean;
    CompareViews: Boolean;
    CompareProcedures: Boolean;
    CompareTriggers: Boolean;
    IncludeDropsForExtraObjects: Boolean;
    IgnoreWhitespaceInCode: Boolean;
  end;

  TCompareDiffItem = record
    Selected: Boolean;
    Category: TCompareObjectCategory;
    ObjectName: string;
    ParentName: string;
    Status: TCompareDiffStatus;
    Summary: string;
    SourceDDL: string;
    TargetDDL: string;
    UpdateSQL: string;
    NeedsSetTerm: Boolean;
  end;
  TCompareDiffItemArray = array of TCompareDiffItem;

  TCompareScriptLineRange = record
    StartLine: Integer; // 1-based line number in combined script (0 = not emitted)
    EndLine: Integer;   // 1-based inclusive last line of item SQL block (0 = not emitted)
  end;
  TCompareScriptLineRangeArray = array of TCompareScriptLineRange;

  { Resultado completo da comparação entre duas bases de dados }
  TCompareResult = class
  public
    DatabaseType: TDatabaseType;
    SourceProfileName: string;
    TargetProfileName: string;
    ElapsedMs: Int64;
    Items: TCompareDiffItemArray;
    Warnings: TStringList;
    constructor Create;
    destructor Destroy; override;
    procedure Clear;
    procedure AddItem(const AItem: TCompareDiffItem);
    function SelectedCount: Integer;
    function BuildCombinedScript(const ASelectedOnly: Boolean = True): string; overload;
    function BuildCombinedScript(
      const ASelectedOnly: Boolean;
      out AItemRanges: TCompareScriptLineRangeArray
    ): string; overload;
  end;

function DefaultCompareOptions: TCompareOptions;
function CompareObjectCategoryToStr(const ACat: TCompareObjectCategory): string;
function CompareDiffStatusToStr(const AStatus: TCompareDiffStatus): string;
function FormatCompareItemScriptHeader(const AItem: TCompareDiffItem): string;

implementation

function DefaultCompareOptions: TCompareOptions;
begin
  Result.CompareTablesAndColumns := True;
  Result.CompareConstraints := True;
  Result.CompareIndexes := True;
  Result.CompareGenerators := True;
  Result.CompareExceptions := True;
  Result.CompareViews := True;
  Result.CompareProcedures := True;
  Result.CompareTriggers := True;
  Result.IncludeDropsForExtraObjects := False;
  Result.IgnoreWhitespaceInCode := True;
end;

function CompareObjectCategoryToStr(const ACat: TCompareObjectCategory): string;
begin
  case ACat of
    cocGenerator: Result := 'Generator / Seq';
    cocException: Result := 'Exception';
    cocTable: Result := 'Tabela';
    cocColumn: Result := 'Campo';
    cocPrimaryKey: Result := 'Primary Key';
    cocForeignKey: Result := 'Foreign Key';
    cocIndex: Result := 'Índice';
    cocView: Result := 'View';
    cocProcedure: Result := 'Procedure';
    cocTrigger: Result := 'Trigger';
  else
    Result := 'Objeto';
  end;
end;

function CompareDiffStatusToStr(const AStatus: TCompareDiffStatus): string;
begin
  case AStatus of
    cdsMissingInTarget: Result := 'Falta no Destino';
    cdsDifferent: Result := 'Diferente';
    cdsExtraInTarget: Result := 'Extra no Destino';
  else
    Result := '---';
  end;
end;

function FormatCompareItemScriptHeader(const AItem: TCompareDiffItem): string;
begin
  Result := Format('-- [%s] %s (%s)', [
    CompareObjectCategoryToStr(AItem.Category),
    AItem.ObjectName,
    CompareDiffStatusToStr(AItem.Status)
  ]);
end;

{ TCompareResult }

constructor TCompareResult.Create;
begin
  inherited Create;
  Warnings := TStringList.Create;
  Clear;
end;

destructor TCompareResult.Destroy;
begin
  Warnings.Free;
  inherited Destroy;
end;

procedure TCompareResult.Clear;
begin
  DatabaseType := dtFirebird;
  SourceProfileName := '';
  TargetProfileName := '';
  ElapsedMs := 0;
  SetLength(Items, 0);
  if Warnings <> nil then
    Warnings.Clear;
end;

procedure TCompareResult.AddItem(const AItem: TCompareDiffItem);
var
  Idx: Integer;
begin
  Idx := Length(Items);
  SetLength(Items, Idx + 1);
  Items[Idx] := AItem;
end;

function TCompareResult.SelectedCount: Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to High(Items) do
    if Items[I].Selected then
      Inc(Result);
end;

function TCompareResult.BuildCombinedScript(const ASelectedOnly: Boolean): string;
var
  Ranges: TCompareScriptLineRangeArray;
begin
  Result := BuildCombinedScript(ASelectedOnly, Ranges);
end;

function TCompareResult.BuildCombinedScript(
  const ASelectedOnly: Boolean;
  out AItemRanges: TCompareScriptLineRangeArray
): string;
var
  SL, BlockLines: TStringList;
  I: Integer;
  Item: TCompareDiffItem;
  SqlBlock: string;
begin
  SetLength(AItemRanges, Length(Items));
  for I := 0 to High(AItemRanges) do
  begin
    AItemRanges[I].StartLine := 0;
    AItemRanges[I].EndLine := 0;
  end;

  SL := TStringList.Create;
  BlockLines := TStringList.Create;
  try
    SL.Add(Format('-- Script de atualização gerado pelo Database Comparer (%s)',
      [DatabaseTypeToStr(DatabaseType)]));
    SL.Add(Format('-- Origem (Modelo): %s', [SourceProfileName]));
    SL.Add(Format('-- Destino (Alvo) : %s', [TargetProfileName]));
    SL.Add(Format('-- Gerado em      : %s', [FormatDateTime('yyyy-mm-dd hh:nn:ss', Now)]));
    SL.Add('');

    for I := 0 to High(Items) do
    begin
      Item := Items[I];
      if ASelectedOnly and (not Item.Selected) then
        Continue;
      SqlBlock := Trim(Item.UpdateSQL);
      if SqlBlock = '' then
        Continue;

      AItemRanges[I].StartLine := SL.Count + 1;
      SL.Add(FormatCompareItemScriptHeader(Item));

      if (DatabaseType = dtFirebird) and Item.NeedsSetTerm then
      begin
        if (SqlBlock <> '') and (SqlBlock[Length(SqlBlock)] = ';') then
          SqlBlock := TrimRight(Copy(SqlBlock, 1, Length(SqlBlock) - 1));
        SL.Add('SET TERM ^ ;');
        BlockLines.Text := SqlBlock + '^';
        SL.AddStrings(BlockLines);
        SL.Add('SET TERM ; ^');
      end
      else
      begin
        if (SqlBlock <> '') and (SqlBlock[Length(SqlBlock)] <> ';') then
          SqlBlock := SqlBlock + ';';
        BlockLines.Text := SqlBlock;
        SL.AddStrings(BlockLines);
      end;
      AItemRanges[I].EndLine := SL.Count;
      SL.Add('');
    end;

    Result := TrimRight(SL.Text) + LineEnding;
  finally
    BlockLines.Free;
    SL.Free;
  end;
end;

end.
