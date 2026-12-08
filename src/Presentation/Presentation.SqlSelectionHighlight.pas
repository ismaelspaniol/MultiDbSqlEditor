unit Presentation.SqlSelectionHighlight;

{$mode objfpc}{$H+}

interface

uses
  Classes,
  SysUtils,
  Graphics,
  Controls,
  Forms,
  SynEdit,
  SynEditTypes,
  SynEditMarkupHighAll;

type
  { Destaca todas as ocorrências do termo selecionado em qualquer TSynEdit }
  TSynEditMarkupSelectionOccurrences = class(TSynEditMarkupHighlightAll)
  private
    FEditor: TCustomSynEdit;
    procedure HandleStatusChanged(Sender: TObject; Changes: TSynStatusChanges);
  public
    constructor Create(ASynEdit: TCustomSynEdit);
    destructor Destroy; override;
    procedure RefreshFromSelection;
  end;

procedure EnsureSqlSelectionHighlight(const AEditor: TSynEdit);
procedure InstallGlobalSqlSelectionHighlightHook;
procedure UninstallGlobalSqlSelectionHighlightHook;

implementation

type
  TSqlSelectionHighlightManager = class
  public
    procedure HandleActiveControlChanged(Sender: TObject; LastControl: TControl);
  end;

var
  GHighlightManager: TSqlSelectionHighlightManager = nil;

function IsSqlIdentByte(const Ch: Char): Boolean; inline;
begin
  Result := Ch in ['A'..'Z', 'a'..'z', '0'..'9', '_', '$', #$80..#$FF];
end;

{ TSynEditMarkupSelectionOccurrences }

constructor TSynEditMarkupSelectionOccurrences.Create(ASynEdit: TCustomSynEdit);
begin
  inherited Create(ASynEdit);
  FEditor := ASynEdit;
  HideSingleMatch := True;

  MarkupInfo.Clear;
  MarkupInfo.Background := RGBToColor(204, 242, 210);
  MarkupInfo.Foreground := clNone;
  MarkupInfo.FrameColor := RGBToColor(102, 187, 118);
  MarkupInfo.FrameEdges := sfeAround;
  MarkupInfo.SetAllPriorities(10);

  if FEditor <> nil then
    FEditor.RegisterStatusChangedHandler(@HandleStatusChanged, [scSelection, scCaretX, scCaretY, scModified]);
end;

destructor TSynEditMarkupSelectionOccurrences.Destroy;
begin
  if FEditor <> nil then
    FEditor.UnRegisterStatusChangedHandler(@HandleStatusChanged);
  FEditor := nil;
  inherited Destroy;
end;

procedure TSynEditMarkupSelectionOccurrences.HandleStatusChanged(
  Sender: TObject;
  Changes: TSynStatusChanges
);
begin
  RefreshFromSelection;
end;

procedure TSynEditMarkupSelectionOccurrences.RefreshFromSelection;
var
  BB, BE: TPoint;
  LineStr, Term: string;
  StartX, EndX, I: Integer;
  HasIdent, AllIdent, LeftBoundOk, RightBoundOk, EdgesNotDollar: Boolean;
  NewOpts: TSynSearchOptions;
begin
  if (FEditor = nil) or (csDestroying in FEditor.ComponentState) or (not FEditor.SelAvail) then
  begin
    if SearchString <> '' then
      SearchString := '';
    Exit;
  end;

  BB := FEditor.BlockBegin;
  BE := FEditor.BlockEnd;
  if (BB.Y <> BE.Y) or (BB.Y < 1) or (BB.Y > FEditor.Lines.Count) then
  begin
    if SearchString <> '' then
      SearchString := '';
    Exit;
  end;

  LineStr := FEditor.Lines[BB.Y - 1];
  StartX := BB.X;
  EndX := BE.X;
  if StartX < 1 then
    StartX := 1;
  if EndX > Length(LineStr) + 1 then
    EndX := Length(LineStr) + 1;

  while (StartX < EndX) and (StartX <= Length(LineStr)) and (LineStr[StartX] <= ' ') do
    Inc(StartX);
  while (EndX > StartX) and (EndX - 1 <= Length(LineStr)) and (LineStr[EndX - 1] <= ' ') do
    Dec(EndX);

  Term := Copy(LineStr, StartX, EndX - StartX);
  if (Term = '') or (Length(Term) > 128) then
  begin
    if SearchString <> '' then
      SearchString := '';
    Exit;
  end;

  HasIdent := False;
  AllIdent := True;
  for I := 1 to Length(Term) do
  begin
    if IsSqlIdentByte(Term[I]) then
      HasIdent := True
    else
      AllIdent := False;
  end;

  if not HasIdent then
  begin
    if SearchString <> '' then
      SearchString := '';
    Exit;
  end;

  LeftBoundOk := (StartX <= 1) or (not IsSqlIdentByte(LineStr[StartX - 1]));
  RightBoundOk := (EndX > Length(LineStr)) or (not IsSqlIdentByte(LineStr[EndX]));
  EdgesNotDollar := (Term[1] <> '$') and (Term[Length(Term)] <> '$');

  if AllIdent and LeftBoundOk and RightBoundOk and EdgesNotDollar then
    NewOpts := [ssoWholeWord]
  else
    NewOpts := [];

  if (SearchString = Term) and (SearchOptions = NewOpts) then
    Exit;

  SearchString := '';
  SearchOptions := NewOpts;
  SearchString := Term;
end;

procedure EnsureSqlSelectionHighlight(const AEditor: TSynEdit);
var
  Markup: TSynEditMarkupSelectionOccurrences;
begin
  if (AEditor = nil) or (csDestroying in AEditor.ComponentState) then
    Exit;
  if AEditor.MarkupByClass[TSynEditMarkupSelectionOccurrences] <> nil then
    Exit;

  Markup := TSynEditMarkupSelectionOccurrences.Create(AEditor);
  AEditor.MarkupManager.AddMarkUp(Markup);
  Markup.RefreshFromSelection;
end;

{ TSqlSelectionHighlightManager }

procedure TSqlSelectionHighlightManager.HandleActiveControlChanged(
  Sender: TObject;
  LastControl: TControl
);
begin
  if (Forms.Screen <> nil) and (Forms.Screen.ActiveControl is TSynEdit) then
    EnsureSqlSelectionHighlight(TSynEdit(Forms.Screen.ActiveControl));
end;

procedure InstallGlobalSqlSelectionHighlightHook;
begin
  if GHighlightManager <> nil then
    Exit;
  GHighlightManager := TSqlSelectionHighlightManager.Create;
  if Forms.Screen <> nil then
  begin
    Forms.Screen.AddHandlerActiveControlChanged(@GHighlightManager.HandleActiveControlChanged, False);
    if Forms.Screen.ActiveControl is TSynEdit then
      EnsureSqlSelectionHighlight(TSynEdit(Forms.Screen.ActiveControl));
  end;
end;

procedure UninstallGlobalSqlSelectionHighlightHook;
begin
  if GHighlightManager = nil then
    Exit;
  if Forms.Screen <> nil then
    Forms.Screen.RemoveHandlerActiveControlChanged(@GHighlightManager.HandleActiveControlChanged);
  FreeAndNil(GHighlightManager);
end;

finalization
  UninstallGlobalSqlSelectionHighlightHook;

end.
