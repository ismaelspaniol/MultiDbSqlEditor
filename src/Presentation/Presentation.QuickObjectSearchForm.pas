unit Presentation.QuickObjectSearchForm;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, StdCtrls, ExtCtrls, LCLType,
  Domain.DatabaseTypes,
  Domain.ConnectionProfile,
  Presentation.UiTheme;

type
  TQuickObjectItem = record
    Profile: TConnectionProfile;
    Kind: TSchemaObjectKind;
    Name: string;
    DatabaseLabel: string;
  end;
  TQuickObjectItemArray = array of TQuickObjectItem;

  { Diálogo de busca rápida de objetos estilo Ctrl+P }
  TQuickObjectSearchForm = class(TForm)
  private
    FItems: TQuickObjectItemArray;
    FFilteredIndices: array of Integer;
    FHasSelected: Boolean;
    FSelectedItem: TQuickObjectItem;
    lblScope: TLabel;
    edtFilter: TEdit;
    lbResults: TListBox;
    lblHint: TLabel;
    procedure BuildUI(const AScopeLabel: string);
    procedure ApplyFilter;
    procedure ConfirmSelection;
    procedure edtFilterChange(Sender: TObject);
    procedure edtFilterKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure lbResultsDblClick(Sender: TObject);
    procedure lbResultsKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  public
    class function Execute(
      const AItems: TQuickObjectItemArray;
      const AScopeLabel: string;
      out ASelected: TQuickObjectItem
    ): Boolean;
  end;

implementation

function QuickKindShortLabel(const AKind: TSchemaObjectKind): string;
begin
  case AKind of
    sokTables:     Result := 'TABELA';
    sokViews:      Result := 'VIEW';
    sokProcedures: Result := 'PROC';
    sokTriggers:   Result := 'TRIGGER';
    sokGenerators: Result := 'GEN';
    sokExceptions: Result := 'EXC';
  else
    Result := SchemaObjectKindToStr(AKind);
  end;
end;

class function TQuickObjectSearchForm.Execute(
  const AItems: TQuickObjectItemArray;
  const AScopeLabel: string;
  out ASelected: TQuickObjectItem
): Boolean;
var
  Frm: TQuickObjectSearchForm;
begin
  ASelected := Default(TQuickObjectItem);
  Frm := TQuickObjectSearchForm.CreateNew(nil);
  try
    Frm.FItems := AItems;
    Frm.BuildUI(AScopeLabel);
    Frm.ApplyFilter;
    Frm.ShowModal;
    Result := Frm.FHasSelected;
    if Result then
      ASelected := Frm.FSelectedItem;
  finally
    Frm.Free;
  end;
end;

procedure TQuickObjectSearchForm.BuildUI(const AScopeLabel: string);
var
  pnlTop: TPanel;
begin
  Caption := 'Ir para Objeto (Ctrl+P)';
  Position := poScreenCenter;
  Width := 620;
  Height := 460;
  KeyPreview := True;

  pnlTop := TPanel.Create(Self);
  pnlTop.Parent := Self;
  pnlTop.Align := alTop;
  pnlTop.Height := 64;
  pnlTop.BevelOuter := bvNone;
  pnlTop.BorderSpacing.Around := 8;

  lblScope := TLabel.Create(Self);
  lblScope.Parent := pnlTop;
  lblScope.Align := alTop;
  lblScope.Caption := AScopeLabel;
  lblScope.Font.Style := [fsBold];
  lblScope.BorderSpacing.Bottom := 6;

  edtFilter := TEdit.Create(Self);
  edtFilter.Parent := pnlTop;
  edtFilter.Align := alTop;
  edtFilter.TextHint := 'Digite o nome da tabela, view, procedure, trigger, generator...';
  edtFilter.OnChange := @edtFilterChange;
  edtFilter.OnKeyDown := @edtFilterKeyDown;

  lblHint := TLabel.Create(Self);
  lblHint.Parent := Self;
  lblHint.Align := alBottom;
  lblHint.Height := 24;
  lblHint.Layout := tlCenter;
  lblHint.BorderSpacing.Left := 10;
  lblHint.BorderSpacing.Bottom := 4;
  lblHint.Caption := 'Enter / Duplo Clique: Abrir   •   ↑ ↓: Navegar   •   Esc: Fechar';

  lbResults := TListBox.Create(Self);
  lbResults.Parent := Self;
  lbResults.Align := alClient;
  lbResults.BorderSpacing.Left := 8;
  lbResults.BorderSpacing.Right := 8;
  lbResults.OnDblClick := @lbResultsDblClick;
  lbResults.OnKeyDown := @lbResultsKeyDown;

  ApplyModernTheme(Self);
  ActiveControl := edtFilter;
end;

procedure TQuickObjectSearchForm.ApplyFilter;
var
  FilterText, DbSuffix, LineText: string;
  I, MatchCount: Integer;
begin
  FilterText := LowerCase(Trim(edtFilter.Text));
  lbResults.Items.BeginUpdate;
  try
    lbResults.Items.Clear;
    SetLength(FFilteredIndices, Length(FItems));
    MatchCount := 0;

    for I := 0 to High(FItems) do
    begin
      if (FilterText = '') or
         (Pos(FilterText, LowerCase(FItems[I].Name)) > 0) or
         (Pos(FilterText, LowerCase(QuickKindShortLabel(FItems[I].Kind))) > 0) then
      begin
        if Trim(FItems[I].DatabaseLabel) <> '' then
          DbSuffix := '   —   ' + FItems[I].DatabaseLabel
        else
          DbSuffix := '';
        LineText := Format('[%s] %s%s', [QuickKindShortLabel(FItems[I].Kind), FItems[I].Name, DbSuffix]);
        lbResults.Items.Add(LineText);
        FFilteredIndices[MatchCount] := I;
        Inc(MatchCount);
        if MatchCount >= 300 then
          Break;
      end;
    end;
    SetLength(FFilteredIndices, MatchCount);
    if lbResults.Items.Count > 0 then
      lbResults.ItemIndex := 0;
  finally
    lbResults.Items.EndUpdate;
  end;
end;

procedure TQuickObjectSearchForm.ConfirmSelection;
var
  Idx: Integer;
begin
  Idx := lbResults.ItemIndex;
  if (Idx < 0) or (Idx >= Length(FFilteredIndices)) then
    Exit;
  FSelectedItem := FItems[FFilteredIndices[Idx]];
  FHasSelected := True;
  ModalResult := mrOk;
end;

procedure TQuickObjectSearchForm.edtFilterChange(Sender: TObject);
begin
  ApplyFilter;
end;

procedure TQuickObjectSearchForm.edtFilterKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    ModalResult := mrCancel;
  end
  else if Key = VK_RETURN then
  begin
    Key := 0;
    ConfirmSelection;
  end
  else if Key = VK_DOWN then
  begin
    Key := 0;
    if lbResults.Items.Count > 0 then
    begin
      if lbResults.ItemIndex < lbResults.Items.Count - 1 then
        lbResults.ItemIndex := lbResults.ItemIndex + 1
      else
        lbResults.ItemIndex := 0;
    end;
  end
  else if Key = VK_UP then
  begin
    Key := 0;
    if lbResults.Items.Count > 0 then
    begin
      if lbResults.ItemIndex > 0 then
        lbResults.ItemIndex := lbResults.ItemIndex - 1
      else
        lbResults.ItemIndex := lbResults.Items.Count - 1;
    end;
  end;
end;

procedure TQuickObjectSearchForm.lbResultsDblClick(Sender: TObject);
begin
  ConfirmSelection;
end;

procedure TQuickObjectSearchForm.lbResultsKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    Key := 0;
    ConfirmSelection;
  end
  else if Key = VK_ESCAPE then
  begin
    Key := 0;
    ModalResult := mrCancel;
  end;
end;

end.
