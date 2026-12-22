unit Presentation.InternalFloatingWindow;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, Math, Forms, Controls, Graphics, ExtCtrls, StdCtrls,
  Buttons, LCLIntf, LCLType,
  Presentation.TabHelpers;

type
  TWinResizeEdge = (
    wreNone, wreLeft, wreRight, wreTop, wreBottom,
    wreTopLeft, wreTopRight, wreBottomLeft, wreBottomRight
  );

  { Janela flutuante interna contida no workspace da aplicação (estilo IBExpert) }
  TInternalFloatingWindow = class(TPanel, IEditorHostWindow)
  private
    FContentFrame: TFrame;
    FOriginalTitle: string;
    FIsActive: Boolean;
    FIsMaximized: Boolean;
    FIsMinimized: Boolean;
    FRestoreBounds: TRect;
    FAccentColor: TColor;
    FDraggingMove: Boolean;
    FDragStartMouse: TPoint;
    FDragStartBounds: TRect;
    FResizeEdge: TWinResizeEdge;
    FOnActivateRequest: TNotifyEvent;
    FOnReattachRequest: TNotifyEvent;
    FOnCloseRequest: TNotifyEvent;
    FOnMinimizeChanged: TNotifyEvent;
    pnlTitleBar: TPanel;
    lblTitle: TLabel;
    btnMinimize: TSpeedButton;
    btnMaximize: TSpeedButton;
    btnDockBack: TSpeedButton;
    btnCloseWin: TSpeedButton;
    function HitTestResizeEdge(const X, Y: Integer): TWinResizeEdge;
    procedure TitleBarMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure TitleBarMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure TitleBarMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure TitleBarDblClick(Sender: TObject);
    procedure btnMinimizeClick(Sender: TObject);
    procedure btnMaximizeClick(Sender: TObject);
    procedure btnDockBackClick(Sender: TObject);
    procedure btnCloseWinClick(Sender: TObject);
  protected
    procedure CreateWnd; override;
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
  public
    constructor CreateInternal(
      AOwner: TComponent;
      AParentHost: TWinControl;
      const ATitle: string;
      const AFrame: TFrame;
      const ACascadeIndex: Integer
    );
    procedure BringWindowToTop;
    procedure SetAccentColor(const AColor: TColor);
    procedure SetActiveVisual(const AActive: Boolean);
    procedure ToggleMaximize;
    procedure ToggleMinimize;
    procedure RestoreFromMinimized;
    procedure SetMinimizedPosition(const ALeft, ATop, AWidth, AHeight: Integer);
    function CurrentNormalBounds: TRect;
    procedure ApplySavedBounds(
      const ALeft, ATop, AWidth, AHeight: Integer;
      const AMaximized: Boolean
    );
    function GetHostTitle: string;
    procedure SetHostTitle(const ATitle: string);
    property ContentFrame: TFrame read FContentFrame write FContentFrame;
    property OriginalTitle: string read FOriginalTitle write FOriginalTitle;
    property IsMaximized: Boolean read FIsMaximized;
    property IsMinimized: Boolean read FIsMinimized;
    property RestoreBounds: TRect read FRestoreBounds;
    property OnActivateRequest: TNotifyEvent read FOnActivateRequest write FOnActivateRequest;
    property OnReattachRequest: TNotifyEvent read FOnReattachRequest write FOnReattachRequest;
    property OnCloseRequest: TNotifyEvent read FOnCloseRequest write FOnCloseRequest;
    property OnMinimizeChanged: TNotifyEvent read FOnMinimizeChanged write FOnMinimizeChanged;
  end;

implementation

constructor TInternalFloatingWindow.CreateInternal(
  AOwner: TComponent;
  AParentHost: TWinControl;
  const ATitle: string;
  const AFrame: TFrame;
  const ACascadeIndex: Integer
);
var
  HostW, HostH, W, H, Offset, L, T: Integer;
begin
  inherited Create(AOwner);
  FOriginalTitle := ATitle;
  FContentFrame := AFrame;
  FAccentColor := 0;
  Parent := AParentHost;
  BevelOuter := bvNone;
  BorderWidth := 4;
  DoubleBuffered := True;
  ControlStyle := ControlStyle - [csSetCaption];

  HostW := 800;
  HostH := 560;
  if AParentHost <> nil then
  begin
    if AParentHost.ClientWidth >= 360 then
      HostW := AParentHost.ClientWidth;
    if AParentHost.ClientHeight >= 240 then
      HostH := AParentHost.ClientHeight;
  end;

  W := Min(Max(620, HostW - 60), Max(340, HostW - 20));
  H := Min(Max(460, HostH - 50), Max(240, HostH - 20));
  Offset := (ACascadeIndex mod 7) * 28;
  L := Min(12 + Offset, Max(4, HostW - W - 8));
  T := Min(12 + Offset, Max(4, HostH - H - 8));
  SetBounds(L, T, W, H);
  FRestoreBounds := BoundsRect;

  pnlTitleBar := TPanel.Create(Self);
  pnlTitleBar.Parent := Self;
  pnlTitleBar.Align := alTop;
  pnlTitleBar.Height := 28;
  pnlTitleBar.BevelOuter := bvNone;
  pnlTitleBar.Color := $003B2A1E;
  pnlTitleBar.OnMouseDown := @TitleBarMouseDown;
  pnlTitleBar.OnMouseMove := @TitleBarMouseMove;
  pnlTitleBar.OnMouseUp := @TitleBarMouseUp;
  pnlTitleBar.OnDblClick := @TitleBarDblClick;

  btnCloseWin := TSpeedButton.Create(Self);
  btnCloseWin.Parent := pnlTitleBar;
  btnCloseWin.Align := alRight;
  btnCloseWin.Width := 28;
  btnCloseWin.Flat := True;
  btnCloseWin.ShowHint := True;
  btnCloseWin.Hint := 'Fechar janela';
  btnCloseWin.Caption := '×';
  btnCloseWin.Font.Style := [fsBold];
  btnCloseWin.Font.Color := clWhite;
  btnCloseWin.OnClick := @btnCloseWinClick;

  btnDockBack := TSpeedButton.Create(Self);
  btnDockBack.Parent := pnlTitleBar;
  btnDockBack.Align := alLeft;
  btnDockBack.Width := 38;
  btnDockBack.BorderSpacing.Left := 4;
  btnDockBack.Flat := True;
  btnDockBack.ShowHint := True;
  btnDockBack.Hint := 'Reacoplar na barra de abas';
  btnDockBack.Caption := 'Aba';
  btnDockBack.Font.Color := clWhite;
  btnDockBack.OnClick := @btnDockBackClick;

  btnMaximize := TSpeedButton.Create(Self);
  btnMaximize.Parent := pnlTitleBar;
  btnMaximize.Align := alRight;
  btnMaximize.Width := 26;
  btnMaximize.Flat := True;
  btnMaximize.ShowHint := True;
  btnMaximize.Hint := 'Maximizar / Restaurar';
  btnMaximize.Caption := '□';
  btnMaximize.Font.Color := clWhite;
  btnMaximize.OnClick := @btnMaximizeClick;

  btnMinimize := TSpeedButton.Create(Self);
  btnMinimize.Parent := pnlTitleBar;
  btnMinimize.Align := alRight;
  btnMinimize.Width := 26;
  btnMinimize.Flat := True;
  btnMinimize.ShowHint := True;
  btnMinimize.Hint := 'Minimizar';
  btnMinimize.Caption := '_';
  btnMinimize.Font.Color := clWhite;
  btnMinimize.OnClick := @btnMinimizeClick;

  lblTitle := TLabel.Create(Self);
  lblTitle.Parent := pnlTitleBar;
  lblTitle.Align := alClient;
  lblTitle.Layout := tlCenter;
  lblTitle.BorderSpacing.Left := 8;
  lblTitle.ShowAccelChar := False;
  lblTitle.Caption := ATitle;
  lblTitle.Font.Style := [fsBold];
  lblTitle.Font.Color := clWhite;
  lblTitle.OnMouseDown := @TitleBarMouseDown;
  lblTitle.OnMouseMove := @TitleBarMouseMove;
  lblTitle.OnMouseUp := @TitleBarMouseUp;
  lblTitle.OnDblClick := @TitleBarDblClick;

  if FContentFrame <> nil then
  begin
    if FContentFrame.Owner <> nil then
      FContentFrame.Owner.RemoveComponent(FContentFrame);
    Self.InsertComponent(FContentFrame);
    FContentFrame.Parent := Self;
    FContentFrame.Align := alClient;
    FContentFrame.Visible := True;
  end;

  SetActiveVisual(True);
end;

procedure TInternalFloatingWindow.CreateWnd;
begin
  inherited CreateWnd;
  {$IFDEF WINDOWS}
  if HandleAllocated and FIsActive then
    LCLIntf.SetWindowPos(Handle, HWND_TOP, 0, 0, 0, 0,
      SWP_NOACTIVATE or SWP_NOMOVE or SWP_NOSIZE);
  {$ENDIF}
end;

procedure TInternalFloatingWindow.BringWindowToTop;
begin
  HandleNeeded;
  BringToFront;
  {$IFDEF WINDOWS}
  if HandleAllocated then
    LCLIntf.SetWindowPos(Handle, HWND_TOP, 0, 0, 0, 0,
      SWP_NOACTIVATE or SWP_NOMOVE or SWP_NOSIZE);
  {$ENDIF}
end;

procedure TInternalFloatingWindow.SetAccentColor(const AColor: TColor);
begin
  FAccentColor := AColor;
  SetActiveVisual(FIsActive);
end;

procedure TInternalFloatingWindow.Paint;
begin
  if FIsActive then
  begin
    if FAccentColor <> 0 then
    begin
      Canvas.Brush.Color := FAccentColor;
      Canvas.Pen.Color := FAccentColor;
    end
    else
    begin
      Canvas.Brush.Color := $003B2A1E;
      Canvas.Pen.Color := $002C1E14;
    end;
  end
  else
  begin
    Canvas.Brush.Color := $00DDE4EE;
    if FAccentColor <> 0 then
      Canvas.Pen.Color := FAccentColor
    else
      Canvas.Pen.Color := $0094A3B8;
  end;
  Canvas.FillRect(ClientRect);
  Canvas.Rectangle(0, 0, Width, Height);
end;

procedure TInternalFloatingWindow.SetActiveVisual(const AActive: Boolean);
var
  TitleTextColor: TColor;
begin
  FIsActive := AActive;
  if FIsActive then
  begin
    if FAccentColor <> 0 then
      pnlTitleBar.Color := FAccentColor
    else
      pnlTitleBar.Color := $003B2A1E;
    TitleTextColor := clWhite;
  end
  else
  begin
    pnlTitleBar.Color := $00DCE3EC;
    TitleTextColor := $00334155;
  end;
  lblTitle.Font.Color := TitleTextColor;
  btnMinimize.Font.Color := TitleTextColor;
  btnMaximize.Font.Color := TitleTextColor;
  btnDockBack.Font.Color := TitleTextColor;
  btnCloseWin.Font.Color := TitleTextColor;
  Invalidate;
end;

function TInternalFloatingWindow.HitTestResizeEdge(const X, Y: Integer): TWinResizeEdge;
const
  EDGE = 6;
var
  NearL, NearR, NearT, NearB: Boolean;
begin
  Result := wreNone;
  if FIsMaximized or FIsMinimized then
    Exit;
  NearL := X <= EDGE;
  NearR := X >= Width - EDGE;
  NearT := Y <= EDGE;
  NearB := Y >= Height - EDGE;

  if NearT and NearL then Result := wreTopLeft
  else if NearT and NearR then Result := wreTopRight
  else if NearB and NearL then Result := wreBottomLeft
  else if NearB and NearR then Result := wreBottomRight
  else if NearL then Result := wreLeft
  else if NearR then Result := wreRight
  else if NearT then Result := wreTop
  else if NearB then Result := wreBottom;
end;

procedure TInternalFloatingWindow.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseDown(Button, Shift, X, Y);
  if Assigned(FOnActivateRequest) then
    FOnActivateRequest(Self);
  if Button = mbLeft then
  begin
    FResizeEdge := HitTestResizeEdge(X, Y);
    if FResizeEdge <> wreNone then
    begin
      FDragStartMouse := Mouse.CursorPos;
      FDragStartBounds := BoundsRect;
    end;
  end;
end;

procedure TInternalFloatingWindow.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  CurPos: TPoint;
  DX, DY, NewL, NewT, NewR, NewB, HostW, HostH: Integer;
  Edge: TWinResizeEdge;
begin
  inherited MouseMove(Shift, X, Y);
  if FResizeEdge <> wreNone then
  begin
    CurPos := Mouse.CursorPos;
    DX := CurPos.X - FDragStartMouse.X;
    DY := CurPos.Y - FDragStartMouse.Y;
    NewL := FDragStartBounds.Left;
    NewT := FDragStartBounds.Top;
    NewR := FDragStartBounds.Right;
    NewB := FDragStartBounds.Bottom;

    HostW := 2000;
    HostH := 2000;
    if Parent <> nil then
    begin
      HostW := Parent.ClientWidth;
      HostH := Parent.ClientHeight;
    end;

    if FResizeEdge in [wreLeft, wreTopLeft, wreBottomLeft] then
      NewL := Min(NewR - 480, Max(0, FDragStartBounds.Left + DX));
    if FResizeEdge in [wreRight, wreTopRight, wreBottomRight] then
      NewR := Max(NewL + 480, Min(HostW, FDragStartBounds.Right + DX));
    if FResizeEdge in [wreTop, wreTopLeft, wreTopRight] then
      NewT := Min(NewB - 300, Max(0, FDragStartBounds.Top + DY));
    if FResizeEdge in [wreBottom, wreBottomLeft, wreBottomRight] then
      NewB := Max(NewT + 300, Min(HostH, FDragStartBounds.Bottom + DY));

    SetBounds(NewL, NewT, NewR - NewL, NewB - NewT);
    Exit;
  end;

  Edge := HitTestResizeEdge(X, Y);
  case Edge of
    wreLeft, wreRight: Cursor := crSizeWE;
    wreTop, wreBottom: Cursor := crSizeNS;
    wreTopLeft, wreBottomRight: Cursor := crSizeNWSE;
    wreTopRight, wreBottomLeft: Cursor := crSizeNESW;
  else
    Cursor := crDefault;
  end;
end;

procedure TInternalFloatingWindow.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseUp(Button, Shift, X, Y);
  FResizeEdge := wreNone;
end;

procedure TInternalFloatingWindow.TitleBarMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if Assigned(FOnActivateRequest) then
    FOnActivateRequest(Self);
  if (Button = mbLeft) and (not FIsMaximized) then
  begin
    FDraggingMove := True;
    FDragStartMouse := Mouse.CursorPos;
    FDragStartBounds := BoundsRect;
  end;
end;

procedure TInternalFloatingWindow.TitleBarMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var
  CurPos: TPoint;
  NewL, NewT, MaxL, MaxT: Integer;
begin
  if not FDraggingMove then
    Exit;
  CurPos := Mouse.CursorPos;
  NewL := FDragStartBounds.Left + (CurPos.X - FDragStartMouse.X);
  NewT := FDragStartBounds.Top + (CurPos.Y - FDragStartMouse.Y);
  if Parent <> nil then
  begin
    MaxL := Max(0, Parent.ClientWidth - 80);
    MaxT := Max(0, Parent.ClientHeight - 32);
    NewL := Max(-Width + 80, Min(MaxL, NewL));
    NewT := Max(0, Min(MaxT, NewT));
  end;
  SetBounds(NewL, NewT, Width, Height);
end;

procedure TInternalFloatingWindow.TitleBarMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  FDraggingMove := False;
end;

procedure TInternalFloatingWindow.TitleBarDblClick(Sender: TObject);
begin
  if FIsMinimized then
    RestoreFromMinimized
  else
    ToggleMaximize;
end;

procedure TInternalFloatingWindow.ToggleMaximize;
begin
  if FIsMinimized then
    RestoreFromMinimized;

  if not FIsMaximized then
  begin
    FRestoreBounds := BoundsRect;
    Align := alClient;
    FIsMaximized := True;
    btnMaximize.Caption := '❐';
  end
  else
  begin
    Align := alNone;
    FIsMaximized := False;
    btnMaximize.Caption := '□';
    BoundsRect := FRestoreBounds;
  end;
end;

procedure TInternalFloatingWindow.ToggleMinimize;
var
  HostH: Integer;
begin
  if not FIsMinimized then
  begin
    if FIsMaximized then
    begin
      Align := alNone;
      FIsMaximized := False;
      btnMaximize.Caption := '□';
    end
    else
      FRestoreBounds := BoundsRect;

    FIsMinimized := True;
    if FContentFrame <> nil then
      FContentFrame.Visible := False;
    HostH := 560;
    if (Parent <> nil) and (Parent.ClientHeight > 0) then
      HostH := Parent.ClientHeight;
    SetBounds(FRestoreBounds.Left, Max(0, HostH - 40), 220, 34);
    if Assigned(FOnMinimizeChanged) then
      FOnMinimizeChanged(Self);
  end
  else
    RestoreFromMinimized;
end;

procedure TInternalFloatingWindow.RestoreFromMinimized;
begin
  if not FIsMinimized then
    Exit;
  FIsMinimized := False;
  if FContentFrame <> nil then
    FContentFrame.Visible := True;
  BoundsRect := FRestoreBounds;
  if Assigned(FOnMinimizeChanged) then
    FOnMinimizeChanged(Self);
end;

procedure TInternalFloatingWindow.SetMinimizedPosition(const ALeft, ATop, AWidth, AHeight: Integer);
begin
  if FIsMinimized then
    SetBounds(ALeft, ATop, AWidth, AHeight);
end;

function TInternalFloatingWindow.CurrentNormalBounds: TRect;
begin
  if FIsMaximized or FIsMinimized then
    Result := FRestoreBounds
  else
    Result := BoundsRect;
end;

procedure TInternalFloatingWindow.ApplySavedBounds(
  const ALeft, ATop, AWidth, AHeight: Integer;
  const AMaximized: Boolean
);
var
  HostW, HostH, MinW, MinH, W, H, L, T: Integer;
begin
  if (AWidth >= 320) and (AHeight >= 200) and
     (not ((AWidth <= 340) and (AHeight <= 220))) then
  begin
    HostW := 1200;
    HostH := 800;
    if Parent <> nil then
    begin
      if Parent.ClientWidth >= 360 then
        HostW := Parent.ClientWidth;
      if Parent.ClientHeight >= 240 then
        HostH := Parent.ClientHeight;
    end;
    MinW := Min(520, Max(360, HostW - 12));
    MinH := Min(340, Max(240, HostH - 12));
    W := Min(Max(AWidth, MinW), Max(MinW, HostW - 12));
    H := Min(Max(AHeight, MinH), Max(MinH, HostH - 12));
    L := Max(0, Min(ALeft, Max(0, HostW - W)));
    T := Max(0, Min(ATop, Max(0, HostH - H)));
    Align := alNone;
    FIsMaximized := False;
    btnMaximize.Caption := '□';
    SetBounds(L, T, W, H);
    FRestoreBounds := BoundsRect;
  end;

  if AMaximized and (not FIsMaximized) then
    ToggleMaximize;
end;

function TInternalFloatingWindow.GetHostTitle: string;
begin
  Result := lblTitle.Caption;
end;

procedure TInternalFloatingWindow.SetHostTitle(const ATitle: string);
begin
  lblTitle.Caption := ATitle;
  if Copy(ATitle, Length(ATitle) - Length(' (Executando...)') + 1, Length(' (Executando...)')) <> ' (Executando...)' then
    FOriginalTitle := ATitle;
end;

procedure TInternalFloatingWindow.btnMinimizeClick(Sender: TObject);
begin
  ToggleMinimize;
end;

procedure TInternalFloatingWindow.btnMaximizeClick(Sender: TObject);
begin
  ToggleMaximize;
end;

procedure TInternalFloatingWindow.btnDockBackClick(Sender: TObject);
begin
  if Assigned(FOnReattachRequest) then
    FOnReattachRequest(Self);
end;

procedure TInternalFloatingWindow.btnCloseWinClick(Sender: TObject);
begin
  if Assigned(FOnCloseRequest) then
    FOnCloseRequest(Self);
end;

end.
