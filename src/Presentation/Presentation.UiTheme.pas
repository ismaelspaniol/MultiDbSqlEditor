unit Presentation.UiTheme;

{$mode objfpc}{$H+}

interface

uses
  Classes,
  SysUtils,
  Graphics,
  Controls,
  Forms,
  ExtCtrls,
  StdCtrls,
  CheckLst,
  ComCtrls,
  Grids,
  Buttons;

const
  UI_COLOR_BG          = TColor($00F0F3F7);
  UI_COLOR_SURFACE     = TColor($00F7F9FC);
  UI_COLOR_TOOLBAR     = TColor($00F4F6F9);
  UI_COLOR_HEADER      = TColor($002C1E14);
  UI_COLOR_GRID_HEADER = TColor($00EBF0F5);
  UI_COLOR_GRID_ALT    = TColor($00FAFCFE);
  UI_COLOR_GRID_LINE   = TColor($00E1E7EF);
  UI_COLOR_TEXT        = TColor($002D3748);
  UI_COLOR_TEXT_MUTED  = TColor($005A6577);
  UI_COLOR_BORDER      = TColor($00DCE2EA);

procedure ApplyModernTheme(const ARoot: TWinControl);
procedure ApplyModernGridTheme(const AGrid: TStringGrid);
procedure InstallGlobalModernTheme;

implementation

function IsMonospaceFont(const AFont: TFont): Boolean;
var
  N: string;
begin
  if AFont = nil then
    Exit(False);
  if AFont.Pitch = fpFixed then
    Exit(True);
  N := LowerCase(Trim(AFont.Name));
  Result := (N = 'consolas') or (N = 'courier new') or (N = 'courier') or
            (N = 'monospace') or (N = 'cascadia code') or (N = 'fira code');
end;

procedure ApplyModernFont(const AFont: TFont);
begin
  if (AFont = nil) or IsMonospaceFont(AFont) then
    Exit;
  {$IFDEF WINDOWS}
  if (AFont.Name = 'default') or (AFont.Name = 'MS Sans Serif') or
     (AFont.Name = 'Tahoma') or (AFont.Name = '') then
    AFont.Name := 'Segoe UI';
  {$ENDIF}
end;

procedure ApplyModernGridTheme(const AGrid: TStringGrid);
begin
  if AGrid = nil then
    Exit;
  AGrid.Flat := True;
  AGrid.Color := clWindow;
  AGrid.FixedColor := UI_COLOR_GRID_HEADER;
  AGrid.AlternateColor := UI_COLOR_GRID_ALT;
  AGrid.GridLineColor := UI_COLOR_GRID_LINE;
  if AGrid.DefaultRowHeight < 24 then
    AGrid.DefaultRowHeight := 24;
  if (AGrid.RowCount > 0) and (AGrid.RowHeights[0] < 26) then
    AGrid.RowHeights[0] := 26;
end;

procedure StyleControlTree(const AControl: TControl);
var
  I: Integer;
  WC: TWinControl;
  Pnl: TPanel;
  FPnl: TFlowPanel;
  Btn: TCustomButton;
begin
  if AControl = nil then
    Exit;

  ApplyModernFont(AControl.Font);

  if AControl is TPanel then
  begin
    Pnl := TPanel(AControl);
    if Pnl.ParentColor or (Pnl.Color = clBtnFace) or (Pnl.Color = clDefault) then
    begin
      Pnl.ParentColor := False;
      if (Pnl.Align = alTop) and (Pnl.Height <= 56) then
        Pnl.Color := UI_COLOR_TOOLBAR
      else
        Pnl.Color := UI_COLOR_SURFACE;
    end;
    if Pnl.BevelOuter = bvRaised then
      Pnl.BevelOuter := bvNone;
    if Pnl.BevelInner <> bvNone then
      Pnl.BevelInner := bvNone;
  end
  else if AControl is TFlowPanel then
  begin
    FPnl := TFlowPanel(AControl);
    if FPnl.ParentColor or (FPnl.Color = clBtnFace) or (FPnl.Color = clDefault) then
    begin
      FPnl.ParentColor := False;
      FPnl.Color := UI_COLOR_TOOLBAR;
    end;
    if FPnl.BevelOuter = bvRaised then
      FPnl.BevelOuter := bvNone;
    if FPnl.BevelInner <> bvNone then
      FPnl.BevelInner := bvNone;
  end
  else if AControl is TGroupBox then
  begin
    if TGroupBox(AControl).ParentColor or (TGroupBox(AControl).Color = clBtnFace) then
    begin
      TGroupBox(AControl).ParentColor := False;
      TGroupBox(AControl).Color := UI_COLOR_SURFACE;
    end;
  end
  else if AControl is TTabSheet then
  begin
    TTabSheet(AControl).Color := UI_COLOR_SURFACE;
  end
  else if AControl is TStringGrid then
    ApplyModernGridTheme(TStringGrid(AControl))
  else if AControl is TTreeView then
  begin
    TTreeView(AControl).BackgroundColor := clWindow;
    TTreeView(AControl).Options := TTreeView(AControl).Options + [tvoThemedDraw];
  end
  else if AControl is TCustomListBox then
  begin
    TCustomListBox(AControl).Color := clWindow;
    if TCustomListBox(AControl).ItemHeight < 22 then
      TCustomListBox(AControl).ItemHeight := 22;
  end
  else if AControl is TMemo then
  begin
    if TMemo(AControl).ReadOnly then
      TMemo(AControl).Color := TColor($00FAFBFD)
    else
      TMemo(AControl).Color := clWindow;
  end
  else if AControl is TSplitter then
  begin
    TSplitter(AControl).Beveled := False;
    TSplitter(AControl).Color := UI_COLOR_BG;
  end
  else if AControl is TCustomButton then
  begin
    Btn := TCustomButton(AControl);
    if Btn.Constraints.MinHeight < 26 then
      Btn.Constraints.MinHeight := 26;
  end;

  if AControl is TWinControl then
  begin
    WC := TWinControl(AControl);
    for I := 0 to WC.ControlCount - 1 do
      StyleControlTree(WC.Controls[I]);
  end;
end;

procedure ApplyModernTheme(const ARoot: TWinControl);
begin
  if ARoot = nil then
    Exit;

  {$IFDEF WINDOWS}
  if not IsMonospaceFont(ARoot.Font) then
  begin
    ARoot.Font.Name := 'Segoe UI';
    if ARoot.Font.Size = 0 then
      ARoot.Font.Size := 9;
  end;
  {$ENDIF}

  if (ARoot is TCustomForm) or (ARoot is TCustomFrame) then
  begin
    if (ARoot.Color = clBtnFace) or (ARoot.Color = clDefault) or (ARoot.Color = clForm) then
      ARoot.Color := UI_COLOR_BG;
  end;

  StyleControlTree(ARoot);
end;

type
  TUiThemeHook = class(TObject)
  public
    procedure HandleFormVisibleChanged(Sender: TObject; Form: TCustomForm);
  end;

var
  GThemeHook: TUiThemeHook = nil;

procedure TUiThemeHook.HandleFormVisibleChanged(Sender: TObject; Form: TCustomForm);
begin
  if (Form = nil) or (not Form.Visible) or (csDestroying in Form.ComponentState) then
    Exit;
  ApplyModernTheme(Form);
end;

procedure InstallGlobalModernTheme;
begin
  if (Forms.Screen = nil) or (GThemeHook <> nil) then
    Exit;
  GThemeHook := TUiThemeHook.Create;
  Forms.Screen.AddHandlerFormVisibleChanged(@GThemeHook.HandleFormVisibleChanged);
end;

finalization
  if (Forms.Screen <> nil) and (GThemeHook <> nil) then
    Forms.Screen.RemoveHandlerFormVisibleChanged(@GThemeHook.HandleFormVisibleChanged);
  FreeAndNil(GThemeHook);

end.
