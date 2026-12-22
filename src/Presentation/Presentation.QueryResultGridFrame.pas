unit Presentation.QueryResultGridFrame;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, Math, DateUtils, Clipbrd, Forms, Controls, Graphics, Dialogs, ExtCtrls, StdCtrls,
  ComCtrls, Grids, Menus, LCLType, Calendar, Spin, fpjson, jsonparser,
  Domain.QueryResult,
  Presentation.UiTheme;

type
  TGridTemporalKind = (
    gtkNone,
    gtkDate,
    gtkTimeStamp
  );

  TGridFooterAggKind = (
    gfaNone,
    gfaSum,
    gfaAvg,
    gfaMin,
    gfaMax,
    gfaCount
  );

  TResultGridExportedEvent = procedure(Sender: TObject; const AFileName: string) of object;
  TResultGridUpdateCellEvent = function(
    const ARowIndex, AColIndex: Integer;
    const AOldRow: TQueryRow;
    const ANewIsNull: Boolean;
    const ANewValue: string;
    out AError: string
  ): Boolean of object;
  TResultGridInsertRowEvent = function(
    const ANewRow: TQueryRow;
    out AError: string
  ): Boolean of object;
  TResultGridDeleteRowEvent = function(
    const AOldRow: TQueryRow;
    out AError: string
  ): Boolean of object;
  TResultGridPopupEvent = procedure(
    Sender: TObject;
    const APopupMenu: TPopupMenu;
    const ADataRowIndex: Integer
  ) of object;

  { Frame reutilizável de exibição, ordenação, edição, cópia e exportação CSV de TQueryResult }
  TQueryResultGridFrame = class(TFrame)
    pnlEditBar: TPanel;
    btnInsertRow: TButton;
    btnSaveNewRow: TButton;
    btnDeleteRow: TButton;
    btnSetNull: TButton;
    lblEditTable: TLabel;
    grdResults: TDrawGrid;
    pnlGridFooter: TPanel;
    lblGridSummary: TLabel;
    dlgSaveCsv: TSaveDialog;
    pmGrid: TPopupMenu;
    miCopyCell: TMenuItem;
    miCopySelection: TMenuItem;
    miCopyRow: TMenuItem;
    miCopyRowWithHeader: TMenuItem;
    miGridSep1: TMenuItem;
    miCopyColName: TMenuItem;
    miGridSep2: TMenuItem;
    miExportCsv: TMenuItem;
    miGridSep3: TMenuItem;
    miInsertRow: TMenuItem;
    miDeleteRow: TMenuItem;
    miSetNull: TMenuItem;
    procedure grdResultsDrawCell(Sender: TObject; aCol, aRow: Integer;
      aRect: TRect; aState: TGridDrawState);
    procedure grdResultsGetEditText(Sender: TObject; aCol, aRow: Integer;
      var aValue: string);
    procedure grdResultsSetEditText(Sender: TObject; aCol, aRow: Integer;
      const aValue: string);
    procedure grdResultsEditingDone(Sender: TObject);
    procedure grdResultsHeaderClick(Sender: TObject; IsColumn: Boolean; Index: Integer);
    procedure grdResultsKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure grdResultsMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure grdResultsTopLeftChanged(Sender: TObject);
    procedure pmGridPopup(Sender: TObject);
    procedure miCopyCellClick(Sender: TObject);
    procedure miCopySelectionClick(Sender: TObject);
    procedure miCopyRowClick(Sender: TObject);
    procedure miCopyRowWithHeaderClick(Sender: TObject);
    procedure miCopyColNameClick(Sender: TObject);
    procedure miExportCsvClick(Sender: TObject);
    procedure btnInsertRowClick(Sender: TObject);
    procedure btnSaveNewRowClick(Sender: TObject);
    procedure btnDeleteRowClick(Sender: TObject);
    procedure btnSetNullClick(Sender: TObject);
  private
    FResult: TQueryResult; // Referência não-proprietária
    FSortCol: Integer;
    FSortAsc: Boolean;
    FLastClickedGridCol: Integer;
    FSortingEnabled: Boolean;
    FExportEnabled: Boolean;
    FEditable: Boolean;
    FEditableTableName: string;
    FNewRowIndex: Integer;
    FHasPendingEdit: Boolean;
    FPendingEditRow: Integer;
    FPendingEditCol: Integer;
    FPendingEditValue: string;
    FEmptyMessage: string;
    pnlTopTools: TPanel;
    lblQuickFilter: TLabel;
    edtQuickFilter: TEdit;
    btnClearFilter: TButton;
    btnToggleInspector: TButton;
    btnToggleRecordView: TButton;
    splSide: TSplitter;
    pnlSide: TPanel;
    pgSide: TPageControl;
    tsInspector: TTabSheet;
    pnlInspectorTop: TPanel;
    lblInspectorMeta: TLabel;
    btnFormatJson: TButton;
    btnCopyInspector: TButton;
    btnCloseSide: TButton;
    memInspector: TMemo;
    tsRecordView: TTabSheet;
    grdRecordView: TStringGrid;
    miFilterByCell: TMenuItem;
    miQuickSearch: TMenuItem;
    miClearFilter: TMenuItem;
    miInspectCell: TMenuItem;
    miRecordView: TMenuItem;
    miSubMenuRecord: TMenuItem;
    miRecCsv: TMenuItem;
    miRecInsert: TMenuItem;
    miRecUpdate: TMenuItem;
    miRecUpsert: TMenuItem;
    miRecJson: TMenuItem;
    miRecMarkdown: TMenuItem;
    miSubMenuAll: TMenuItem;
    miCopyAllCsv: TMenuItem;
    miCopyAsInClause: TMenuItem;
    miCopySelectedInsert: TMenuItem;
    miAllInsert: TMenuItem;
    miAllUpdate: TMenuItem;
    miAllUpsert: TMenuItem;
    miAllJson: TMenuItem;
    miAllMarkdown: TMenuItem;
    FFilteredRowIndices: array of Integer;
    FFilterActive: Boolean;
    FUpdatingFilterUI: Boolean;
    edtFindColumn: TEdit;
    miFindColumn: TMenuItem;
    FUpdatingFindColUI: Boolean;
    FMatchedColumnIndex: Integer;
    FNavigationEnabled: Boolean;
    btnGoToLastRow: TButton;
    FShowSummaryFooter: Boolean;
    FColAggKinds: array of TGridFooterAggKind;
    FColAggTexts: array of string;
    FColAggRawValues: array of string;
    FFooterClickedCol: Integer;
    pnlSummaryFooter: TPanel;
    pbSummaryFooter: TPaintBox;
    btnToggleSummaryFooter: TButton;
    miToggleSummaryFooter: TMenuItem;
    pmFooterAgg: TPopupMenu;
    miAggSum: TMenuItem;
    miAggAvg: TMenuItem;
    miAggMin: TMenuItem;
    miAggMax: TMenuItem;
    miAggCount: TMenuItem;
    miAggNone: TMenuItem;
    miAggClearAll: TMenuItem;
    miAggCopyValue: TMenuItem;
    miEditDateTime: TMenuItem;
    btnPickDateTime: TButton;
    FPendingDatePickerClick: Boolean;
    FPendingDatePickerCol: Integer;
    FPendingDatePickerRow: Integer;
    FOnNeedMoreRows: TNotifyEvent;
    FOnRequestFetchAll: TNotifyEvent;
    FOnExportedCsv: TResultGridExportedEvent;
    FOnUpdateCell: TResultGridUpdateCellEvent;
    FOnInsertRow: TResultGridInsertRowEvent;
    FOnDeleteRow: TResultGridDeleteRowEvent;
    FOnBeforePopup: TResultGridPopupEvent;
    procedure EnsureExtendedControls;
    procedure btnGoToLastRowClick(Sender: TObject);
    procedure SetNavigationEnabled(const AValue: Boolean);
    procedure UpdateNavigationButtonsState;
    procedure grdResultsSelection(Sender: TObject; aCol, aRow: Integer);
    procedure edtQuickFilterChange(Sender: TObject);
    procedure edtQuickFilterKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure edtFindColumnChange(Sender: TObject);
    procedure edtFindColumnKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure edtFindColumnKeyPress(Sender: TObject; var Key: Char);
    procedure miFindColumnClick(Sender: TObject);
    function FindMatchingColumnIndex(
      const ASearchText: string;
      const ADirection: Integer;
      const AFromCol: Integer
    ): Integer;
    procedure FocusColumnByIndex(const AColIndex: Integer; const AFocusGrid: Boolean);
    procedure btnClearFilterClick(Sender: TObject);
    procedure btnToggleInspectorClick(Sender: TObject);
    procedure btnToggleRecordViewClick(Sender: TObject);
    procedure btnFormatJsonClick(Sender: TObject);
    procedure btnCopyInspectorClick(Sender: TObject);
    procedure btnCloseSideClick(Sender: TObject);
    procedure miFilterByCellClick(Sender: TObject);
    procedure miQuickSearchClick(Sender: TObject);
    procedure miClearFilterClick(Sender: TObject);
    procedure miInspectCellClick(Sender: TObject);
    procedure miRecordViewClick(Sender: TObject);
    procedure miRecCsvClick(Sender: TObject);
    procedure miRecInsertClick(Sender: TObject);
    procedure miRecUpdateClick(Sender: TObject);
    procedure miRecUpsertClick(Sender: TObject);
    procedure miRecJsonClick(Sender: TObject);
    procedure miRecMarkdownClick(Sender: TObject);
    procedure miCopyAllCsvClick(Sender: TObject);
    procedure miCopyAsInClauseClick(Sender: TObject);
    procedure miCopySelectedInsertClick(Sender: TObject);
    procedure btnToggleSummaryFooterClick(Sender: TObject);
    procedure pbSummaryFooterPaint(Sender: TObject);
    procedure pbSummaryFooterMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure miAggKindClick(Sender: TObject);
    procedure miAggClearAllClick(Sender: TObject);
    procedure miAggCopyValueClick(Sender: TObject);
    procedure grdResultsHeaderSized(Sender: TObject; IsColumn: Boolean; Index: Integer);
    procedure grdResultsResize(Sender: TObject);
    function FooterColAtX(const AX: Integer): Integer;
    function IsColumnAggregatable(const AColIndex: Integer): Boolean;
    procedure SetShowSummaryFooter(const AVisible: Boolean);
    procedure ComputeColumnAggregate(
      const AColIndex: Integer;
      const AKind: TGridFooterAggKind;
      out ADisplayText, ARawText: string
    );
    procedure RecalculateSummaryFooter;
    procedure miAllInsertClick(Sender: TObject);
    procedure miAllUpdateClick(Sender: TObject);
    procedure miAllUpsertClick(Sender: TObject);
    procedure miAllJsonClick(Sender: TObject);
    procedure miAllMarkdownClick(Sender: TObject);
    function DataRowIndexForGridRow(const AGridRow: Integer): Integer;
    function VisibleDataRowCount: Integer;
    procedure ApplyQuickFilter;
    procedure OpenSidePanel(const AShowRecordView: Boolean);
    procedure UpdateSidePanelContent;
    function TryFormatJsonText(const AText: string; out AFormatted: string): Boolean;
    function BuildSelectionAggregationSuffix: string;
    function FormatCellSqlValue(const AColIndex: Integer; const ARow: TQueryRow): string;
    function BuildCsvForRows(const ARowIndices: array of Integer): string;
    function BuildInsertSqlForRows(const ARowIndices: array of Integer): string;
    function BuildUpdateSqlForRows(const ARowIndices: array of Integer): string;
    function BuildUpsertSqlForRows(const ARowIndices: array of Integer): string;
    function BuildJsonForRows(const ARowIndices: array of Integer): string;
    function BuildMarkdownForRows(const ARowIndices: array of Integer): string;
    function BuildHtmlForRows(const ARowIndices: array of Integer): string;
    function CollectSingleRecordIndex: TIntegerDynArray;
    function CollectAllQueryRowIndices: TIntegerDynArray;
    function CollectTargetDataRowIndices(const AAllVisible: Boolean): TIntegerDynArray;
    procedure SetEmptyMessage(const AValue: string);
    procedure UpdateEditButtonsState;
    procedure CommitPendingCellEdit;
    function GetColumnTemporalKind(const AColIndex: Integer): TGridTemporalKind;
    function TryParseTemporalCellText(const AText: string; out ADateTime: TDateTime): Boolean;
    procedure OpenDateTimePickerForCurrentCell;
    procedure HandleDeferredOpenDateTimePicker(Data: PtrInt);
    procedure grdResultsMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure miEditDateTimeClick(Sender: TObject);
    function GetGridCellText(const ACol, ARow: Integer): string;
    procedure CopySelectedCell;
    procedure CopySelectedRange;
    procedure CopyCurrentRow(const AIncludeHeader: Boolean);
    procedure CopyCurrentColumnName;
    function EscapeCsvField(const AValue: string): string;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure SetResult(
      const AResult: TQueryResult;
      const AResetSort: Boolean = True;
      const AAutoFit: Boolean = True
    );
    procedure SetEditable(const AEditable: Boolean; const ATableName: string = '');
    procedure RefreshRowCount;
    procedure UpdateSummaryText;
    procedure SetCustomSummary(const AText: string);
    procedure AutoFitColumns;
    function CanExportCsv: Boolean;
    function ExportToCsv: Boolean;
    function IsNearBottom(const AThreshold: Integer = 10): Boolean;
    procedure ScrollToLastRow;
    procedure GoToLastRow;
    property SortingEnabled: Boolean read FSortingEnabled write FSortingEnabled;
    property ExportEnabled: Boolean read FExportEnabled write FExportEnabled;
    property NavigationEnabled: Boolean read FNavigationEnabled write SetNavigationEnabled;
    property EmptyMessage: string read FEmptyMessage write SetEmptyMessage;
    property OnNeedMoreRows: TNotifyEvent read FOnNeedMoreRows write FOnNeedMoreRows;
    property OnRequestFetchAll: TNotifyEvent read FOnRequestFetchAll write FOnRequestFetchAll;
    property OnExportedCsv: TResultGridExportedEvent read FOnExportedCsv write FOnExportedCsv;
    property OnUpdateCell: TResultGridUpdateCellEvent read FOnUpdateCell write FOnUpdateCell;
    property OnInsertRow: TResultGridInsertRowEvent read FOnInsertRow write FOnInsertRow;
    property OnDeleteRow: TResultGridDeleteRowEvent read FOnDeleteRow write FOnDeleteRow;
    property OnBeforePopup: TResultGridPopupEvent read FOnBeforePopup write FOnBeforePopup;
  end;

implementation

{$R *.lfm}

constructor TQueryResultGridFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FResult := nil;
  FSortCol := -1;
  FSortAsc := True;
  FLastClickedGridCol := -1;
  FSortingEnabled := True;
  FExportEnabled := True;
  FEditable := False;
  FNewRowIndex := -1;
  FHasPendingEdit := False;
  FFilterActive := False;
  FUpdatingFilterUI := False;
  FUpdatingFindColUI := False;
  FMatchedColumnIndex := -1;
  FPendingDatePickerClick := False;
  FPendingDatePickerCol := -1;
  FPendingDatePickerRow := -1;
  FNavigationEnabled := True;
  FEmptyMessage := 'Nenhuma consulta executada.';
  EnsureExtendedControls;
  ApplyModernTheme(Self);
end;

destructor TQueryResultGridFrame.Destroy;
begin
  if Forms.Application <> nil then
    Forms.Application.RemoveAsyncCalls(Self);
  inherited Destroy;
end;

procedure TQueryResultGridFrame.EnsureExtendedControls;
var
  SepItem: TMenuItem;
begin
  if pnlTopTools <> nil then
    Exit;

  pnlTopTools := TPanel.Create(Self);
  pnlTopTools.Parent := Self;
  pnlTopTools.Align := alTop;
  pnlTopTools.Height := 30;
  pnlTopTools.BevelOuter := bvNone;
  pnlTopTools.Visible := False;

  lblQuickFilter := TLabel.Create(Self);
  lblQuickFilter.Parent := pnlTopTools;
  lblQuickFilter.Left := 6;
  lblQuickFilter.Top := 7;
  lblQuickFilter.Caption := 'Filtro rápido:';

  edtQuickFilter := TEdit.Create(Self);
  edtQuickFilter.Parent := pnlTopTools;
  edtQuickFilter.Left := 84;
  edtQuickFilter.Top := 3;
  edtQuickFilter.Width := 230;
  edtQuickFilter.TextHint := 'Pesquisar nas linhas carregadas (Esc limpa)...';
  edtQuickFilter.OnChange := @edtQuickFilterChange;
  edtQuickFilter.OnKeyDown := @edtQuickFilterKeyDown;

  btnClearFilter := TButton.Create(Self);
  btnClearFilter.Parent := pnlTopTools;
  btnClearFilter.Left := 320;
  btnClearFilter.Top := 3;
  btnClearFilter.Width := 68;
  btnClearFilter.Height := 24;
  btnClearFilter.Caption := 'Limpar';
  btnClearFilter.OnClick := @btnClearFilterClick;

  btnToggleInspector := TButton.Create(Self);
  btnToggleInspector.Parent := pnlTopTools;
  btnToggleInspector.Left := 396;
  btnToggleInspector.Top := 3;
  btnToggleInspector.Width := 110;
  btnToggleInspector.Height := 24;
  btnToggleInspector.Caption := 'Valor / JSON';
  btnToggleInspector.OnClick := @btnToggleInspectorClick;

  btnToggleRecordView := TButton.Create(Self);
  btnToggleRecordView.Parent := pnlTopTools;
  btnToggleRecordView.Left := 512;
  btnToggleRecordView.Top := 3;
  btnToggleRecordView.Width := 115;
  btnToggleRecordView.Height := 24;
  btnToggleRecordView.Caption := 'Visão Registro';
  btnToggleRecordView.OnClick := @btnToggleRecordViewClick;

  pnlSide := TPanel.Create(Self);
  pnlSide.Parent := Self;
  pnlSide.Align := alRight;
  pnlSide.Width := 320;
  pnlSide.BevelOuter := bvNone;
  pnlSide.Visible := False;

  splSide := TSplitter.Create(Self);
  splSide.Parent := Self;
  splSide.Align := alRight;
  splSide.Width := 5;
  splSide.Visible := False;

  pgSide := TPageControl.Create(Self);
  pgSide.Parent := pnlSide;
  pgSide.Align := alClient;

  tsInspector := TTabSheet.Create(pgSide);
  tsInspector.PageControl := pgSide;
  tsInspector.Caption := 'Valor / JSON';

  pnlInspectorTop := TPanel.Create(Self);
  pnlInspectorTop.Parent := tsInspector;
  pnlInspectorTop.Align := alTop;
  pnlInspectorTop.Height := 54;
  pnlInspectorTop.BevelOuter := bvNone;

  lblInspectorMeta := TLabel.Create(Self);
  lblInspectorMeta.Parent := pnlInspectorTop;
  lblInspectorMeta.Left := 6;
  lblInspectorMeta.Top := 4;
  lblInspectorMeta.Caption := 'Célula:';

  btnFormatJson := TButton.Create(Self);
  btnFormatJson.Parent := pnlInspectorTop;
  btnFormatJson.Left := 6;
  btnFormatJson.Top := 24;
  btnFormatJson.Width := 95;
  btnFormatJson.Height := 24;
  btnFormatJson.Caption := 'Formatar JSON';
  btnFormatJson.OnClick := @btnFormatJsonClick;

  btnCopyInspector := TButton.Create(Self);
  btnCopyInspector.Parent := pnlInspectorTop;
  btnCopyInspector.Left := 106;
  btnCopyInspector.Top := 24;
  btnCopyInspector.Width := 75;
  btnCopyInspector.Height := 24;
  btnCopyInspector.Caption := 'Copiar';
  btnCopyInspector.OnClick := @btnCopyInspectorClick;

  btnCloseSide := TButton.Create(Self);
  btnCloseSide.Parent := pnlInspectorTop;
  btnCloseSide.Left := 186;
  btnCloseSide.Top := 24;
  btnCloseSide.Width := 70;
  btnCloseSide.Height := 24;
  btnCloseSide.Caption := 'Fechar';
  btnCloseSide.OnClick := @btnCloseSideClick;

  memInspector := TMemo.Create(Self);
  memInspector.Parent := tsInspector;
  memInspector.Align := alClient;
  memInspector.ReadOnly := True;
  memInspector.ScrollBars := ssBoth;
  memInspector.WordWrap := True;

  tsRecordView := TTabSheet.Create(pgSide);
  tsRecordView.PageControl := pgSide;
  tsRecordView.Caption := 'Visão Registro';

  grdRecordView := TStringGrid.Create(Self);
  grdRecordView.Parent := tsRecordView;
  grdRecordView.Align := alClient;
  grdRecordView.ColCount := 3;
  grdRecordView.FixedCols := 0;
  grdRecordView.FixedRows := 1;
  grdRecordView.RowCount := 1;
  grdRecordView.Options := [goFixedVertLine, goFixedHorzLine, goVertLine, goHorzLine, goColSizing, goThumbTracking];
  grdRecordView.Cells[0, 0] := 'Campo';
  grdRecordView.Cells[1, 0] := 'Tipo';
  grdRecordView.Cells[2, 0] := 'Valor';
  grdRecordView.ColWidths[0] := 110;
  grdRecordView.ColWidths[1] := 75;
  grdRecordView.ColWidths[2] := 120;

  if grdResults <> nil then
  begin
    grdResults.OnSelection := @grdResultsSelection;
    grdResults.OnHeaderSized := @grdResultsHeaderSized;
    grdResults.OnResize := @grdResultsResize;
    grdResults.OnMouseUp := @grdResultsMouseUp;
  end;

  if pnlEditBar <> nil then
  begin
    btnPickDateTime := TButton.Create(Self);
    btnPickDateTime.Parent := pnlEditBar;
    btnPickDateTime.Left := 384;
    btnPickDateTime.Top := 3;
    btnPickDateTime.Width := 104;
    btnPickDateTime.Height := 24;
    btnPickDateTime.Caption := 'Data / Hora...';
    btnPickDateTime.Hint := 'Selecionar data/hora no calendário para a célula atual (F2)';
    btnPickDateTime.ShowHint := True;
    btnPickDateTime.Enabled := False;
    btnPickDateTime.OnClick := @miEditDateTimeClick;
    if lblEditTable <> nil then
    begin
      lblEditTable.Left := 496;
      lblEditTable.Width := Max(80, pnlEditBar.ClientWidth - 504);
    end;
  end;

  if pnlGridFooter <> nil then
  begin
    pnlGridFooter.AutoSize := False;
    pnlGridFooter.Height := 30;
    pnlGridFooter.Constraints.MinHeight := 30;
    if lblGridSummary <> nil then
      lblGridSummary.Layout := tlCenter;

    edtFindColumn := TEdit.Create(Self);
    edtFindColumn.Parent := pnlGridFooter;
    edtFindColumn.Left := 8000;
    edtFindColumn.Align := alRight;
    edtFindColumn.Width := 170;
    edtFindColumn.BorderSpacing.Top := 3;
    edtFindColumn.BorderSpacing.Bottom := 3;
    edtFindColumn.BorderSpacing.Left := 6;
    edtFindColumn.BorderSpacing.Right := 4;
    edtFindColumn.TextHint := 'Ir para coluna...';
    edtFindColumn.Hint := 'Digite parte do nome da coluna para posicionar o cursor (↑/↓ próximo, Enter foca o grid, Esc limpa)';
    edtFindColumn.ShowHint := True;
    edtFindColumn.Enabled := False;
    edtFindColumn.OnChange := @edtFindColumnChange;
    edtFindColumn.OnKeyDown := @edtFindColumnKeyDown;
    edtFindColumn.OnKeyPress := @edtFindColumnKeyPress;

    btnToggleSummaryFooter := TButton.Create(Self);
    btnToggleSummaryFooter.Parent := pnlGridFooter;
    btnToggleSummaryFooter.Left := 9000;
    btnToggleSummaryFooter.Align := alRight;
    btnToggleSummaryFooter.AutoSize := True;
    btnToggleSummaryFooter.Constraints.MinWidth := 86;
    btnToggleSummaryFooter.BorderSpacing.Top := 2;
    btnToggleSummaryFooter.BorderSpacing.Bottom := 2;
    btnToggleSummaryFooter.BorderSpacing.Right := 4;
    btnToggleSummaryFooter.BorderSpacing.Left := 4;
    btnToggleSummaryFooter.Caption := 'Σ Totais';
    btnToggleSummaryFooter.Hint := 'Exibir ou ocultar o rodapé de somas/totais por coluna (estilo IBExpert)';
    btnToggleSummaryFooter.ShowHint := True;
    btnToggleSummaryFooter.OnClick := @btnToggleSummaryFooterClick;

    btnGoToLastRow := TButton.Create(Self);
    btnGoToLastRow.Parent := pnlGridFooter;
    btnGoToLastRow.Left := 10000;
    btnGoToLastRow.Align := alRight;
    btnGoToLastRow.AutoSize := True;
    btnGoToLastRow.Constraints.MinWidth := 125;
    btnGoToLastRow.BorderSpacing.Top := 2;
    btnGoToLastRow.BorderSpacing.Bottom := 2;
    btnGoToLastRow.BorderSpacing.Right := 4;
    btnGoToLastRow.BorderSpacing.Left := 6;
    btnGoToLastRow.Caption := 'Último Registro >>';
    btnGoToLastRow.Hint := 'Ir até o último registro (carrega os registros restantes se necessário)';
    btnGoToLastRow.ShowHint := True;
    btnGoToLastRow.Enabled := False;
    btnGoToLastRow.OnClick := @btnGoToLastRowClick;
  end;

  if (pnlSummaryFooter = nil) and (pnlGridFooter <> nil) then
  begin
    pnlSummaryFooter := TPanel.Create(Self);
    pnlSummaryFooter.Parent := Self;
    pnlSummaryFooter.Align := alBottom;
    pnlSummaryFooter.Height := 26;
    pnlSummaryFooter.BevelOuter := bvNone;
    pnlSummaryFooter.Color := $00EDF2F7;
    pnlSummaryFooter.Visible := False;
    pnlSummaryFooter.Top := pnlGridFooter.Top - 1;

    pbSummaryFooter := TPaintBox.Create(Self);
    pbSummaryFooter.Parent := pnlSummaryFooter;
    pbSummaryFooter.Align := alClient;
    pbSummaryFooter.ShowHint := True;
    pbSummaryFooter.Hint := 'Clique em qualquer coluna para escolher Soma, Média, Mín, Máx ou Contagem';
    pbSummaryFooter.OnPaint := @pbSummaryFooterPaint;
    pbSummaryFooter.OnMouseDown := @pbSummaryFooterMouseDown;
  end;

  if pmFooterAgg = nil then
  begin
    pmFooterAgg := TPopupMenu.Create(Self);

    miAggSum := TMenuItem.Create(pmFooterAgg);
    miAggSum.Caption := 'Soma (SUM)';
    miAggSum.Tag := Ord(gfaSum);
    miAggSum.OnClick := @miAggKindClick;
    pmFooterAgg.Items.Add(miAggSum);

    miAggAvg := TMenuItem.Create(pmFooterAgg);
    miAggAvg.Caption := 'Média (AVG)';
    miAggAvg.Tag := Ord(gfaAvg);
    miAggAvg.OnClick := @miAggKindClick;
    pmFooterAgg.Items.Add(miAggAvg);

    miAggMin := TMenuItem.Create(pmFooterAgg);
    miAggMin.Caption := 'Mínimo (MIN)';
    miAggMin.Tag := Ord(gfaMin);
    miAggMin.OnClick := @miAggKindClick;
    pmFooterAgg.Items.Add(miAggMin);

    miAggMax := TMenuItem.Create(pmFooterAgg);
    miAggMax.Caption := 'Máximo (MAX)';
    miAggMax.Tag := Ord(gfaMax);
    miAggMax.OnClick := @miAggKindClick;
    pmFooterAgg.Items.Add(miAggMax);

    miAggCount := TMenuItem.Create(pmFooterAgg);
    miAggCount.Caption := 'Contagem (COUNT)';
    miAggCount.Tag := Ord(gfaCount);
    miAggCount.OnClick := @miAggKindClick;
    pmFooterAgg.Items.Add(miAggCount);

    SepItem := TMenuItem.Create(pmFooterAgg);
    SepItem.Caption := '-';
    pmFooterAgg.Items.Add(SepItem);

    miAggNone := TMenuItem.Create(pmFooterAgg);
    miAggNone.Caption := 'Nenhum (Limpar Coluna)';
    miAggNone.Tag := Ord(gfaNone);
    miAggNone.OnClick := @miAggKindClick;
    pmFooterAgg.Items.Add(miAggNone);

    miAggClearAll := TMenuItem.Create(pmFooterAgg);
    miAggClearAll.Caption := 'Limpar Todas as Colunas';
    miAggClearAll.OnClick := @miAggClearAllClick;
    pmFooterAgg.Items.Add(miAggClearAll);

    SepItem := TMenuItem.Create(pmFooterAgg);
    SepItem.Caption := '-';
    pmFooterAgg.Items.Add(SepItem);

    miAggCopyValue := TMenuItem.Create(pmFooterAgg);
    miAggCopyValue.Caption := 'Copiar Valor do Rodapé';
    miAggCopyValue.OnClick := @miAggCopyValueClick;
    pmFooterAgg.Items.Add(miAggCopyValue);
  end;

  if dlgSaveCsv <> nil then
  begin
    dlgSaveCsv.Filter :=
      'CSV - Consulta Inteira (*.csv)|*.csv|' +
      'SQL INSERT - Consulta Inteira (*.sql)|*.sql|' +
      'SQL UPDATE - Consulta Inteira (*.sql)|*.sql|' +
      'SQL INSERT OR UPDATE - Consulta Inteira (*.sql)|*.sql|' +
      'JSON - Consulta Inteira (*.json)|*.json|' +
      'Tabela Markdown - Consulta Inteira (*.md)|*.md|' +
      'HTML - Consulta Inteira (*.html)|*.html|' +
      'Todos os arquivos (*.*)|*.*';
  end;

  if pmGrid <> nil then
  begin
    miCopyRow.Caption := 'Copiar Registro Atual (TSV sem Cabeçalhos)';
    miCopyRowWithHeader.Caption := 'Copiar Registro Atual (TSV com Cabeçalhos)';
    miExportCsv.Caption := 'Exportar Consulta Inteira em Arquivo (CSV / SQL / JSON / MD / HTML)...';

    miCopyAsInClause := TMenuItem.Create(pmGrid);
    miCopyAsInClause.Caption := 'Copiar Seleção como IN (...)';
    miCopyAsInClause.OnClick := @miCopyAsInClauseClick;
    pmGrid.Items.Insert(pmGrid.Items.IndexOf(miCopySelection) + 1, miCopyAsInClause);

    miCopySelectedInsert := TMenuItem.Create(pmGrid);
    miCopySelectedInsert.Caption := 'Gerar INSERT das Linhas Selecionadas';
    miCopySelectedInsert.OnClick := @miCopySelectedInsertClick;
    pmGrid.Items.Insert(pmGrid.Items.IndexOf(miCopyAsInClause) + 1, miCopySelectedInsert);

    miSubMenuRecord := TMenuItem.Create(pmGrid);
    miSubMenuRecord.Caption := 'Gerar / Copiar do Registro Atual';
    pmGrid.Items.Insert(pmGrid.Items.IndexOf(miGridSep1), miSubMenuRecord);

    miRecCsv := TMenuItem.Create(pmGrid);
    miRecCsv.Caption := 'Copiar Registro Atual (CSV com Cabeçalhos)';
    miRecCsv.OnClick := @miRecCsvClick;
    miSubMenuRecord.Add(miRecCsv);

    miRecInsert := TMenuItem.Create(pmGrid);
    miRecInsert.Caption := 'Gerar INSERT do Registro Atual';
    miRecInsert.OnClick := @miRecInsertClick;
    miSubMenuRecord.Add(miRecInsert);

    miRecUpdate := TMenuItem.Create(pmGrid);
    miRecUpdate.Caption := 'Gerar UPDATE do Registro Atual';
    miRecUpdate.OnClick := @miRecUpdateClick;
    miSubMenuRecord.Add(miRecUpdate);

    miRecUpsert := TMenuItem.Create(pmGrid);
    miRecUpsert.Caption := 'Gerar INSERT OR UPDATE do Registro Atual';
    miRecUpsert.OnClick := @miRecUpsertClick;
    miSubMenuRecord.Add(miRecUpsert);

    miRecJson := TMenuItem.Create(pmGrid);
    miRecJson.Caption := 'Gerar JSON do Registro Atual';
    miRecJson.OnClick := @miRecJsonClick;
    miSubMenuRecord.Add(miRecJson);

    miRecMarkdown := TMenuItem.Create(pmGrid);
    miRecMarkdown.Caption := 'Gerar Markdown do Registro Atual';
    miRecMarkdown.OnClick := @miRecMarkdownClick;
    miSubMenuRecord.Add(miRecMarkdown);

    miSubMenuAll := TMenuItem.Create(pmGrid);
    miSubMenuAll.Caption := 'Gerar / Copiar da Consulta Inteira';
    pmGrid.Items.Insert(pmGrid.Items.IndexOf(miGridSep1), miSubMenuAll);

    miCopyAllCsv := TMenuItem.Create(pmGrid);
    miCopyAllCsv.Caption := 'Copiar Consulta Inteira (CSV com Cabeçalhos)';
    miCopyAllCsv.OnClick := @miCopyAllCsvClick;
    miSubMenuAll.Add(miCopyAllCsv);

    miAllInsert := TMenuItem.Create(pmGrid);
    miAllInsert.Caption := 'Gerar INSERTs da Consulta Inteira';
    miAllInsert.OnClick := @miAllInsertClick;
    miSubMenuAll.Add(miAllInsert);

    miAllUpdate := TMenuItem.Create(pmGrid);
    miAllUpdate.Caption := 'Gerar UPDATEs da Consulta Inteira';
    miAllUpdate.OnClick := @miAllUpdateClick;
    miSubMenuAll.Add(miAllUpdate);

    miAllUpsert := TMenuItem.Create(pmGrid);
    miAllUpsert.Caption := 'Gerar INSERT OR UPDATEs da Consulta Inteira';
    miAllUpsert.OnClick := @miAllUpsertClick;
    miSubMenuAll.Add(miAllUpsert);

    miAllJson := TMenuItem.Create(pmGrid);
    miAllJson.Caption := 'Gerar JSON da Consulta Inteira';
    miAllJson.OnClick := @miAllJsonClick;
    miSubMenuAll.Add(miAllJson);

    miAllMarkdown := TMenuItem.Create(pmGrid);
    miAllMarkdown.Caption := 'Gerar Markdown da Consulta Inteira';
    miAllMarkdown.OnClick := @miAllMarkdownClick;
    miSubMenuAll.Add(miAllMarkdown);

    miToggleSummaryFooter := TMenuItem.Create(pmGrid);
    miToggleSummaryFooter.Caption := 'Exibir Rodapé de Totais (Soma / Média / Mín / Máx)';
    miToggleSummaryFooter.OnClick := @btnToggleSummaryFooterClick;
    pmGrid.Items.Insert(pmGrid.Items.IndexOf(miGridSep2), miToggleSummaryFooter);

    SepItem := TMenuItem.Create(pmGrid);
    SepItem.Caption := '-';
    pmGrid.Items.Insert(pmGrid.Items.IndexOf(miGridSep2), SepItem);

    miInspectCell := TMenuItem.Create(pmGrid);
    miInspectCell.Caption := 'Inspecionar Valor / JSON...';
    miInspectCell.OnClick := @miInspectCellClick;
    pmGrid.Items.Insert(pmGrid.Items.IndexOf(miGridSep2), miInspectCell);

    miRecordView := TMenuItem.Create(pmGrid);
    miRecordView.Caption := 'Visão Vertical do Registro...';
    miRecordView.OnClick := @miRecordViewClick;
    pmGrid.Items.Insert(pmGrid.Items.IndexOf(miGridSep2), miRecordView);

    miFilterByCell := TMenuItem.Create(pmGrid);
    miFilterByCell.Caption := 'Filtrar por Valor desta Célula';
    miFilterByCell.OnClick := @miFilterByCellClick;
    pmGrid.Items.Insert(pmGrid.Items.IndexOf(miGridSep2), miFilterByCell);

    miQuickSearch := TMenuItem.Create(pmGrid);
    miQuickSearch.Caption := 'Busca Rápida no Grid (Ctrl+F)...';
    miQuickSearch.OnClick := @miQuickSearchClick;
    pmGrid.Items.Insert(pmGrid.Items.IndexOf(miGridSep2), miQuickSearch);

    miFindColumn := TMenuItem.Create(pmGrid);
    miFindColumn.Caption := 'Ir para Coluna (Ctrl+G)...';
    miFindColumn.OnClick := @miFindColumnClick;
    pmGrid.Items.Insert(pmGrid.Items.IndexOf(miGridSep2), miFindColumn);

    miClearFilter := TMenuItem.Create(pmGrid);
    miClearFilter.Caption := 'Limpar Filtro Local';
    miClearFilter.OnClick := @miClearFilterClick;
    pmGrid.Items.Insert(pmGrid.Items.IndexOf(miGridSep2), miClearFilter);

    miEditDateTime := TMenuItem.Create(pmGrid);
    miEditDateTime.Caption := 'Selecionar Data / Hora (F2)...';
    miEditDateTime.OnClick := @miEditDateTimeClick;
    pmGrid.Items.Insert(pmGrid.Items.IndexOf(miSetNull) + 1, miEditDateTime);
  end;
end;

procedure TQueryResultGridFrame.SetEditable(const AEditable: Boolean; const ATableName: string);
begin
  FEditable := AEditable and (FResult <> nil) and FResult.HasResultSet and (FResult.ColumnCount > 0);
  FEditableTableName := ATableName;
  FNewRowIndex := -1;
  FHasPendingEdit := False;

  if FEditable then
  begin
    grdResults.Options := grdResults.Options + [goEditing];
    if pnlEditBar <> nil then
      pnlEditBar.Visible := True;
    if lblEditTable <> nil then
      lblEditTable.Caption := Format('Edição: %s (use Commit/Rollback acima)', [FEditableTableName]);
  end
  else
  begin
    grdResults.Options := grdResults.Options - [goEditing];
    if pnlEditBar <> nil then
      pnlEditBar.Visible := False;
  end;
  UpdateEditButtonsState;
end;

procedure TQueryResultGridFrame.UpdateEditButtonsState;
var
  HasValidRow: Boolean;
begin
  HasValidRow := FEditable and (FResult <> nil) and (FResult.RowCount > 0) and
    (DataRowIndexForGridRow(grdResults.Row) >= 0);
  if btnInsertRow <> nil then
    btnInsertRow.Enabled := FEditable and (FNewRowIndex < 0);
  if btnSaveNewRow <> nil then
    btnSaveNewRow.Enabled := FEditable and (FNewRowIndex >= 0);
  if btnDeleteRow <> nil then
    btnDeleteRow.Enabled := HasValidRow;
  if btnSetNull <> nil then
    btnSetNull.Enabled := HasValidRow and (grdResults.Col >= 0) and (grdResults.Col < FResult.ColumnCount);
  if btnPickDateTime <> nil then
    btnPickDateTime.Enabled := HasValidRow and (grdResults.Col >= 0) and
      (grdResults.Col < FResult.ColumnCount) and
      (GetColumnTemporalKind(grdResults.Col) <> gtkNone);
end;

procedure TQueryResultGridFrame.SetEmptyMessage(const AValue: string);
begin
  FEmptyMessage := AValue;
  if (FResult = nil) and (lblGridSummary <> nil) then
    lblGridSummary.Caption := FEmptyMessage;
end;

procedure TQueryResultGridFrame.SetResult(
  const AResult: TQueryResult;
  const AResetSort: Boolean;
  const AAutoFit: Boolean
);
begin
  FResult := AResult;
  FNewRowIndex := -1;
  FHasPendingEdit := False;
  FFilterActive := False;
  SetLength(FFilteredRowIndices, 0);
  FMatchedColumnIndex := -1;
  if edtFindColumn <> nil then
  begin
    FUpdatingFindColUI := True;
    try
      edtFindColumn.Text := '';
      edtFindColumn.Color := clWindow;
      edtFindColumn.Enabled := (FResult <> nil) and FResult.HasResultSet and (FResult.ColumnCount > 0);
    finally
      FUpdatingFindColUI := False;
    end;
  end;
  if edtQuickFilter <> nil then
  begin
    FUpdatingFilterUI := True;
    try
      edtQuickFilter.Text := '';
    finally
      FUpdatingFilterUI := False;
    end;
  end;
  if AResetSort then
  begin
    FSortCol := -1;
    FSortAsc := True;
    FLastClickedGridCol := -1;
  end;

  if (FResult = nil) or (not FResult.HasResultSet) or (FResult.ColumnCount = 0) then
  begin
    grdResults.ColCount := 1;
    grdResults.RowCount := 1;
    grdResults.Invalidate;
    RecalculateSummaryFooter;
    UpdateSummaryText;
    UpdateSidePanelContent;
    UpdateNavigationButtonsState;
    Exit;
  end;

  grdResults.ColCount := FResult.ColumnCount;
  grdResults.RowCount := FResult.RowCount + 1;
  grdResults.FixedRows := 1;
  if AResetSort or (Length(FColAggKinds) <> FResult.ColumnCount) then
    SetLength(FColAggKinds, 0);
  if AAutoFit then
    AutoFitColumns;
  grdResults.Invalidate;
  RecalculateSummaryFooter;
  UpdateSummaryText;
  UpdateSidePanelContent;
  UpdateNavigationButtonsState;
end;

procedure TQueryResultGridFrame.RefreshRowCount;
begin
  if FFilterActive then
  begin
    ApplyQuickFilter;
    Exit;
  end;
  if (FResult = nil) or (not FResult.HasResultSet) or (FResult.ColumnCount = 0) then
    grdResults.RowCount := 1
  else
    grdResults.RowCount := Max(1, FResult.RowCount + 1);
  RecalculateSummaryFooter;
  UpdateSummaryText;
  UpdateSidePanelContent;
  UpdateNavigationButtonsState;
end;

procedure TQueryResultGridFrame.UpdateSummaryText;
var
  MemInfo, FilterSuffix, AggSuffix: string;
begin
  if (FResult = nil) or (not FResult.HasResultSet) then
  begin
    if (FResult <> nil) and (Trim(FResult.MessageText) <> '') then
      lblGridSummary.Caption := FResult.MessageText
    else
      lblGridSummary.Caption := FEmptyMessage;
    Exit;
  end;

  if FResult.MemoryLimitBytes > 0 then
    MemInfo := Format('%s / %s', [
      FormatByteSize(FResult.EstimatedMemoryBytes),
      FormatByteSize(FResult.MemoryLimitBytes)
    ])
  else
    MemInfo := Format('%s (sem limite)', [FormatByteSize(FResult.EstimatedMemoryBytes)]);

  if FFilterActive then
    FilterSuffix := Format(' | Filtro: %d/%d', [Length(FFilteredRowIndices), FResult.RowCount])
  else
    FilterSuffix := '';
  AggSuffix := BuildSelectionAggregationSuffix;

  if FResult.SpilledToDisk then
    lblGridSummary.Caption := Format(
      '[ARMAZENADO EM DISCO] %d registro(s) | Tempo: %d ms%s%s',
      [FResult.RowCount, FResult.ExecutionTimeMs, FilterSuffix, AggSuffix]
    )
  else if FResult.SystemMemoryLow then
    lblGridSummary.Caption := Format(
      '[PROTEÇÃO RAM DO SO] %d registro(s) mantidos | RAM: %s | Tempo: %d ms%s%s',
      [FResult.RowCount, MemInfo, FResult.ExecutionTimeMs, FilterSuffix, AggSuffix]
    )
  else if FResult.MemoryLimitReached then
    lblGridSummary.Caption := Format(
      '[LIMITE RAM ATINGIDO] %d registro(s) mantidos | RAM: %s | Tempo: %d ms%s%s',
      [FResult.RowCount, MemInfo, FResult.ExecutionTimeMs, FilterSuffix, AggSuffix]
    )
  else if FResult.HasMoreRows then
    lblGridSummary.Caption := Format(
      'Registros carregados: %d (role para carregar mais ou clique em Fetch All) | RAM: %s | Tempo: %d ms%s%s',
      [FResult.RowCount, MemInfo, FResult.ExecutionTimeMs, FilterSuffix, AggSuffix]
    )
  else
    lblGridSummary.Caption := Format(
      'Total de registros: %d | RAM: %s | Tempo: %d ms%s%s',
      [FResult.RowCount, MemInfo, FResult.ExecutionTimeMs, FilterSuffix, AggSuffix]
    );
end;

procedure TQueryResultGridFrame.SetCustomSummary(const AText: string);
begin
  if lblGridSummary <> nil then
    lblGridSummary.Caption := AText;
end;

procedure TQueryResultGridFrame.AutoFitColumns;
var
  C, R, MaxRows, W, ColW: Integer;
  CanMeasure: Boolean;
  HeaderText, CellText: string;
  Row: TQueryRow;
begin
  if (FResult = nil) or (not FResult.HasResultSet) or (FResult.ColumnCount = 0) then
    Exit;

  CanMeasure := grdResults.HandleAllocated;
  if not CanMeasure then
  begin
    for C := 0 to FResult.ColumnCount - 1 do
      grdResults.ColWidths[C] := 150;
    Exit;
  end;

  MaxRows := Min(50, FResult.RowCount);
  grdResults.Canvas.Font.Assign(grdResults.Font);

  for C := 0 to FResult.ColumnCount - 1 do
  begin
    grdResults.Canvas.Font.Style := [fsBold];
    HeaderText := FResult.GetColumn(C).Name + ' ▲';
    ColW := grdResults.Canvas.TextWidth(HeaderText) + 20;

    grdResults.Canvas.Font.Style := [];
    for R := 0 to MaxRows - 1 do
    begin
      Row := FResult.GetRow(R);
      if C < Length(Row) then
      begin
        if Row[C].IsNull then
          CellText := '(NULL)'
        else
          CellText := Row[C].AsText;
        W := grdResults.Canvas.TextWidth(CellText) + 16;
        if W > ColW then
          ColW := W;
      end;
    end;

    if ColW < 70 then
      ColW := 70
    else if ColW > 320 then
      ColW := 320;
    grdResults.ColWidths[C] := ColW;
  end;
  if FShowSummaryFooter and (pbSummaryFooter <> nil) then
    pbSummaryFooter.Invalidate;
end;

function TQueryResultGridFrame.IsNearBottom(const AThreshold: Integer): Boolean;
begin
  Result := (grdResults.TopRow + grdResults.VisibleRowCount >= grdResults.RowCount - AThreshold);
end;

procedure TQueryResultGridFrame.SetNavigationEnabled(const AValue: Boolean);
begin
  if FNavigationEnabled = AValue then
    Exit;
  FNavigationEnabled := AValue;
  UpdateNavigationButtonsState;
end;

procedure TQueryResultGridFrame.UpdateNavigationButtonsState;
begin
  if btnGoToLastRow <> nil then
    btnGoToLastRow.Enabled := FNavigationEnabled and (FResult <> nil) and
      FResult.HasResultSet and (VisibleDataRowCount > 0);
end;

procedure TQueryResultGridFrame.ScrollToLastRow;
var
  LastGridRow, TargetTop: Integer;
begin
  if (FResult = nil) or (not FResult.HasResultSet) or (VisibleDataRowCount <= 0) then
    Exit;

  if grdResults.EditorMode then
    grdResults.EditorMode := False;

  LastGridRow := Min(VisibleDataRowCount, grdResults.RowCount - 1);
  if LastGridRow < 1 then
    Exit;

  if (grdResults.Col < 0) or (grdResults.Col >= grdResults.ColCount) then
    grdResults.Col := 0;
  grdResults.Row := LastGridRow;
  TargetTop := Max(1, LastGridRow - Max(1, grdResults.VisibleRowCount) + 1);
  grdResults.TopRow := TargetTop;
  grdResults.Invalidate;
  UpdateSummaryText;
  UpdateSidePanelContent;
  UpdateEditButtonsState;
  if grdResults.CanFocus then
    grdResults.SetFocus;
end;

procedure TQueryResultGridFrame.GoToLastRow;
begin
  if (not FNavigationEnabled) or (FResult = nil) or (not FResult.HasResultSet) or (VisibleDataRowCount <= 0) then
    Exit;

  if FResult.HasMoreRows then
  begin
    if Assigned(FOnRequestFetchAll) then
    begin
      FOnRequestFetchAll(Self);
      Exit;
    end;

    Screen.Cursor := crHourGlass;
    try
      FResult.FetchAll;
      RefreshRowCount;
    finally
      Screen.Cursor := crDefault;
    end;
  end;

  ScrollToLastRow;
end;

procedure TQueryResultGridFrame.btnGoToLastRowClick(Sender: TObject);
begin
  GoToLastRow;
end;

procedure TQueryResultGridFrame.grdResultsTopLeftChanged(Sender: TObject);
begin
  if FShowSummaryFooter and (pbSummaryFooter <> nil) then
    pbSummaryFooter.Invalidate;
  if Assigned(FOnNeedMoreRows) and IsNearBottom(10) then
    FOnNeedMoreRows(Self);
end;

procedure TQueryResultGridFrame.grdResultsHeaderClick(Sender: TObject; IsColumn: Boolean; Index: Integer);
begin
  if (not FSortingEnabled) or (not IsColumn) or (FResult = nil) or (not FResult.HasResultSet) then
    Exit;
  if (Index < 0) or (Index >= FResult.ColumnCount) then
    Exit;

  if FSortCol = Index then
    FSortAsc := not FSortAsc
  else
  begin
    FSortCol := Index;
    FSortAsc := True;
  end;

  FResult.SortByColumn(FSortCol, FSortAsc);
  if FFilterActive then
    ApplyQuickFilter
  else
  begin
    grdResults.Invalidate;
    UpdateSidePanelContent;
  end;
end;

procedure TQueryResultGridFrame.grdResultsDrawCell(Sender: TObject; aCol, aRow: Integer;
  aRect: TRect; aState: TGridDrawState);
var
  CellText: string;
  Row: TQueryRow;
  TextRect, BtnRect: TRect;
  IsCellSelected, ShowPickerBtn: Boolean;
  DataIdx: Integer;
begin
  if (FResult = nil) or (not FResult.HasResultSet) or (FResult.ColumnCount = 0) then
    Exit;

  TextRect := aRect;
  InflateRect(TextRect, -4, -2);

  if aRow = 0 then
  begin
    if aCol < FResult.ColumnCount then
    begin
      grdResults.Canvas.Font.Style := [fsBold];
      if (FMatchedColumnIndex >= 0) and (aCol = FMatchedColumnIndex) then
      begin
        grdResults.Canvas.Brush.Color := RGBToColor(219, 234, 254);
        grdResults.Canvas.FillRect(aRect);
        grdResults.Canvas.Font.Color := RGBToColor(30, 64, 175);
      end
      else
        grdResults.Canvas.Font.Color := clWindowText;
      CellText := FResult.GetColumn(aCol).Name;
      if aCol = FSortCol then
      begin
        if FSortAsc then
          CellText := CellText + ' ▲'
        else
          CellText := CellText + ' ▼';
      end;
      grdResults.Canvas.TextRect(TextRect, TextRect.Left, TextRect.Top, CellText);
    end;
    Exit;
  end;

  DataIdx := DataRowIndexForGridRow(aRow);
  if (DataIdx >= 0) and (DataIdx < FResult.RowCount) and (aCol < FResult.ColumnCount) then
  begin
    IsCellSelected := (gdSelected in aState) and
      ((not (gdFocused in aState)) or
       (goDrawFocusSelected in grdResults.Options) or
       ((goRowSelect in grdResults.Options) and not (goRelaxedRowSelect in grdResults.Options)));

    Row := FResult.GetRow(DataIdx);
    if (not IsCellSelected) and (DataIdx = FNewRowIndex) then
    begin
      grdResults.Canvas.Brush.Color := RGBToColor(240, 253, 244);
      grdResults.Canvas.FillRect(aRect);
    end;
    if (aCol >= Length(Row)) or Row[aCol].IsNull then
    begin
      grdResults.Canvas.Font.Style := [fsItalic];
      if not IsCellSelected then
        grdResults.Canvas.Font.Color := clGrayText;
      CellText := '(NULL)';
    end
    else
    begin
      grdResults.Canvas.Font.Style := [];
      if not IsCellSelected then
        grdResults.Canvas.Font.Color := clWindowText;
      CellText := Row[aCol].AsText;
    end;

    ShowPickerBtn := FEditable and (aCol = grdResults.Col) and (aRow = grdResults.Row) and
      (GetColumnTemporalKind(aCol) <> gtkNone) and ((aRect.Right - aRect.Left) >= 44);
    if ShowPickerBtn then
    begin
      BtnRect := Rect(aRect.Right - 20, aRect.Top + 1, aRect.Right - 1, aRect.Bottom - 1);
      TextRect.Right := BtnRect.Left - 2;
    end;

    grdResults.Canvas.TextRect(TextRect, TextRect.Left, TextRect.Top, CellText);

    if ShowPickerBtn then
    begin
      grdResults.Canvas.Brush.Style := bsSolid;
      grdResults.Canvas.Brush.Color := $00E8EDF4;
      grdResults.Canvas.Pen.Color := $0094A3B8;
      grdResults.Canvas.Rectangle(BtnRect);
      grdResults.Canvas.Font.Style := [fsBold];
      grdResults.Canvas.Font.Color := $001E293B;
      grdResults.Canvas.TextRect(
        BtnRect,
        BtnRect.Left + Max(2, (BtnRect.Right - BtnRect.Left - grdResults.Canvas.TextWidth('...')) div 2),
        BtnRect.Top + Max(0, (BtnRect.Bottom - BtnRect.Top - grdResults.Canvas.TextHeight('...')) div 2),
        '...'
      );
    end;
  end;
end;

function TQueryResultGridFrame.GetGridCellText(const ACol, ARow: Integer): string;
var
  RowData: TQueryRow;
  DataIdx: Integer;
begin
  Result := '';
  if (FResult = nil) or (not FResult.HasResultSet) then
    Exit;
  DataIdx := DataRowIndexForGridRow(ARow);
  if (DataIdx < 0) or (DataIdx >= FResult.RowCount) then
    Exit;
  if (ACol < 0) or (ACol >= FResult.ColumnCount) then
    Exit;

  RowData := FResult.GetRow(DataIdx);
  if (ACol < Length(RowData)) and (not RowData[ACol].IsNull) then
    Result := RowData[ACol].AsText;
end;

procedure TQueryResultGridFrame.CopySelectedCell;
begin
  if (FResult = nil) or (not FResult.HasResultSet) or
     (FResult.RowCount = 0) or (FResult.ColumnCount = 0) then
    Exit;
  if (grdResults.Row < 1) or (grdResults.Col < 0) then
    Exit;
  Clipboard.AsText := GetGridCellText(grdResults.Col, grdResults.Row);
end;

procedure TQueryResultGridFrame.CopySelectedRange;
var
  Sel: TGridRect;
  R, C, MinR, MaxR, MinC, MaxC: Integer;
  SL: TStringList;
  LineText: string;
begin
  if (FResult = nil) or (not FResult.HasResultSet) or
     (FResult.RowCount = 0) or (FResult.ColumnCount = 0) then
    Exit;

  Sel := grdResults.Selection;
  MinR := Max(1, Min(Sel.Top, Sel.Bottom));
  MaxR := Min(VisibleDataRowCount, Max(Sel.Top, Sel.Bottom));
  MinC := Max(0, Min(Sel.Left, Sel.Right));
  MaxC := Min(FResult.ColumnCount - 1, Max(Sel.Left, Sel.Right));
  if (MinR > MaxR) or (MinC > MaxC) then
    Exit;

  SL := TStringList.Create;
  try
    for R := MinR to MaxR do
    begin
      LineText := '';
      for C := MinC to MaxC do
      begin
        if C > MinC then
          LineText := LineText + #9;
        LineText := LineText + GetGridCellText(C, R);
      end;
      SL.Add(LineText);
    end;
    Clipboard.AsText := SL.Text;
  finally
    SL.Free;
  end;
end;

procedure TQueryResultGridFrame.CopyCurrentRow(const AIncludeHeader: Boolean);
var
  C, DataRow: Integer;
  HeaderLine, DataLine: string;
begin
  if (FResult = nil) or (not FResult.HasResultSet) or
     (FResult.RowCount = 0) or (FResult.ColumnCount = 0) then
    Exit;

  DataRow := grdResults.Row;
  if DataRowIndexForGridRow(DataRow) < 0 then
    Exit;

  HeaderLine := '';
  DataLine := '';
  for C := 0 to FResult.ColumnCount - 1 do
  begin
    if C > 0 then
    begin
      HeaderLine := HeaderLine + #9;
      DataLine := DataLine + #9;
    end;
    if AIncludeHeader then
      HeaderLine := HeaderLine + FResult.GetColumn(C).Name;
    DataLine := DataLine + GetGridCellText(C, DataRow);
  end;

  if AIncludeHeader then
    Clipboard.AsText := HeaderLine + LineEnding + DataLine
  else
    Clipboard.AsText := DataLine;
end;

procedure TQueryResultGridFrame.CopyCurrentColumnName;
var
  TargetCol: Integer;
begin
  if (FResult = nil) or (not FResult.HasResultSet) or (FResult.ColumnCount = 0) then
    Exit;

  TargetCol := FLastClickedGridCol;
  if (TargetCol < 0) or (TargetCol >= FResult.ColumnCount) then
    TargetCol := grdResults.Col;
  if (TargetCol >= 0) and (TargetCol < FResult.ColumnCount) then
    Clipboard.AsText := FResult.GetColumn(TargetCol).Name;
end;

procedure TQueryResultGridFrame.grdResultsKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  Sel: TGridRect;
begin
  if (ssCtrl in Shift) and ((Key = VK_C) or (Key = Ord('C'))) then
  begin
    Key := 0;
    Sel := grdResults.Selection;
    if (Sel.Left <> Sel.Right) or (Sel.Top <> Sel.Bottom) then
      CopySelectedRange
    else
      CopySelectedCell;
  end
  else if (ssCtrl in Shift) and ((Key = VK_F) or (Key = Ord('F'))) then
  begin
    Key := 0;
    miQuickSearchClick(nil);
  end
  else if (ssCtrl in Shift) and (Key = Ord('G')) then
  begin
    Key := 0;
    miFindColumnClick(nil);
  end
  else if FEditable and (Key = VK_F2) and (Shift = []) and
          (DataRowIndexForGridRow(grdResults.Row) >= 0) and
          (GetColumnTemporalKind(grdResults.Col) <> gtkNone) then
  begin
    Key := 0;
    OpenDateTimePickerForCurrentCell;
  end;
end;

procedure TQueryResultGridFrame.grdResultsMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  ACol, ARow: Integer;
  Sel: TGridRect;
  CellR: TRect;
  InSelection: Boolean;
begin
  if Button = mbLeft then
  begin
    FPendingDatePickerClick := False;
    if FEditable and (FResult <> nil) and FResult.HasResultSet then
    begin
      grdResults.MouseToCell(X, Y, ACol, ARow);
      if (ACol = grdResults.Col) and (ARow = grdResults.Row) and
         (DataRowIndexForGridRow(ARow) >= 0) and
         (GetColumnTemporalKind(ACol) <> gtkNone) then
      begin
        CellR := grdResults.CellRect(ACol, ARow);
        if ((CellR.Right - CellR.Left) >= 44) and
           (X >= CellR.Right - 20) and (X <= CellR.Right) then
        begin
          FPendingDatePickerClick := True;
          FPendingDatePickerCol := ACol;
          FPendingDatePickerRow := ARow;
        end;
      end;
    end;
    Exit;
  end;

  if Button <> mbRight then
    Exit;

  grdResults.MouseToCell(X, Y, ACol, ARow);
  FLastClickedGridCol := ACol;
  if (ACol >= 0) and (ARow >= 1) and (FResult <> nil) and
     (ACol < FResult.ColumnCount) and (DataRowIndexForGridRow(ARow) >= 0) then
  begin
    Sel := grdResults.Selection;
    InSelection := (ACol >= Min(Sel.Left, Sel.Right)) and (ACol <= Max(Sel.Left, Sel.Right)) and
                   (ARow >= Min(Sel.Top, Sel.Bottom)) and (ARow <= Max(Sel.Top, Sel.Bottom));
    if not InSelection then
    begin
      grdResults.Col := ACol;
      grdResults.Row := ARow;
    end;
  end;
end;

procedure TQueryResultGridFrame.pmGridPopup(Sender: TObject);
var
  HasGrid, HasRows, HasValidRow, HasValidCell: Boolean;
begin
  HasGrid := (FResult <> nil) and FResult.HasResultSet and (FResult.ColumnCount > 0);
  HasRows := HasGrid and (VisibleDataRowCount > 0);
  HasValidRow := HasRows and (DataRowIndexForGridRow(grdResults.Row) >= 0);
  HasValidCell := HasValidRow and (grdResults.Col >= 0) and (grdResults.Col < FResult.ColumnCount);

  miCopyCell.Enabled := HasValidCell;
  miCopySelection.Enabled := HasRows;
  if miCopyAsInClause <> nil then
    miCopyAsInClause.Enabled := HasRows;
  if miCopySelectedInsert <> nil then
    miCopySelectedInsert.Enabled := HasRows;
  miCopyRow.Enabled := HasValidRow;
  miCopyRowWithHeader.Enabled := HasValidRow;
  if miSubMenuRecord <> nil then
    miSubMenuRecord.Enabled := HasValidRow;
  if miSubMenuAll <> nil then
    miSubMenuAll.Enabled := HasRows;
  miCopyColName.Enabled := HasGrid and (((FLastClickedGridCol >= 0) and (FLastClickedGridCol < FResult.ColumnCount)) or
    ((grdResults.Col >= 0) and (grdResults.Col < FResult.ColumnCount)));
  if miInspectCell <> nil then
    miInspectCell.Enabled := HasValidCell;
  if miToggleSummaryFooter <> nil then
  begin
    miToggleSummaryFooter.Enabled := HasGrid;
    miToggleSummaryFooter.Checked := FShowSummaryFooter;
  end;
  if miRecordView <> nil then
    miRecordView.Enabled := HasValidRow;
  if miFilterByCell <> nil then
    miFilterByCell.Enabled := HasValidCell;
  if miQuickSearch <> nil then
    miQuickSearch.Enabled := HasGrid;
  if miFindColumn <> nil then
    miFindColumn.Enabled := HasGrid;
  if miClearFilter <> nil then
    miClearFilter.Enabled := FFilterActive;
  miGridSep2.Visible := FExportEnabled;
  miExportCsv.Visible := FExportEnabled;
  miExportCsv.Enabled := FExportEnabled and CanExportCsv;

  miGridSep3.Visible := FEditable;
  miInsertRow.Visible := FEditable;
  miInsertRow.Enabled := FEditable and (FNewRowIndex < 0) and (not FFilterActive);
  miDeleteRow.Visible := FEditable;
  miDeleteRow.Enabled := FEditable and HasValidRow;
  miSetNull.Visible := FEditable;
  miSetNull.Enabled := FEditable and HasValidCell;
  if miEditDateTime <> nil then
  begin
    miEditDateTime.Visible := FEditable;
    miEditDateTime.Enabled := FEditable and HasValidCell and
      (GetColumnTemporalKind(grdResults.Col) <> gtkNone);
  end;

  if Assigned(FOnBeforePopup) then
    FOnBeforePopup(Self, pmGrid, DataRowIndexForGridRow(grdResults.Row));
end;

procedure TQueryResultGridFrame.grdResultsGetEditText(Sender: TObject; aCol, aRow: Integer;
  var aValue: string);
begin
  aValue := GetGridCellText(aCol, aRow);
end;

procedure TQueryResultGridFrame.grdResultsSetEditText(Sender: TObject; aCol, aRow: Integer;
  const aValue: string);
var
  DataIdx: Integer;
begin
  DataIdx := DataRowIndexForGridRow(aRow);
  if (not FEditable) or (FResult = nil) or (DataIdx < 0) or (DataIdx >= FResult.RowCount) then
    Exit;
  FPendingEditRow := DataIdx;
  FPendingEditCol := aCol;
  FPendingEditValue := aValue;
  FHasPendingEdit := True;
end;

procedure TQueryResultGridFrame.CommitPendingCellEdit;
var
  OldRow: TQueryRow;
  OldIsNull: Boolean;
  OldText, Err: string;
begin
  if (not FHasPendingEdit) or (not FEditable) or (FResult = nil) then
  begin
    FHasPendingEdit := False;
    Exit;
  end;
  FHasPendingEdit := False;

  if (FPendingEditRow < 0) or (FPendingEditRow >= FResult.RowCount) or
     (FPendingEditCol < 0) or (FPendingEditCol >= FResult.ColumnCount) then
    Exit;

  OldRow := FResult.GetRow(FPendingEditRow);
  OldIsNull := (FPendingEditCol >= Length(OldRow)) or OldRow[FPendingEditCol].IsNull;
  if OldIsNull then
    OldText := ''
  else
    OldText := OldRow[FPendingEditCol].AsText;

  { If cell was NULL and user left it empty without typing, keep NULL }
  if OldIsNull and (FPendingEditValue = '') then
    Exit;
  if (not OldIsNull) and (FPendingEditValue = OldText) then
    Exit;

  if FPendingEditRow = FNewRowIndex then
  begin
    FResult.UpdateCell(FPendingEditRow, FPendingEditCol, False, FPendingEditValue);
    grdResults.Invalidate;
    RecalculateSummaryFooter;
    Exit;
  end;

  if Assigned(FOnUpdateCell) then
  begin
    if FOnUpdateCell(FPendingEditRow, FPendingEditCol, OldRow, False, FPendingEditValue, Err) then
    begin
      FResult.UpdateCell(FPendingEditRow, FPendingEditCol, False, FPendingEditValue);
      grdResults.Invalidate;
      RecalculateSummaryFooter;
    end
    else
      MessageDlg('Erro ao Atualizar Célula', Err, mtError, [mbOK], 0);
  end;
end;

procedure TQueryResultGridFrame.grdResultsEditingDone(Sender: TObject);
begin
  CommitPendingCellEdit;
end;

procedure TQueryResultGridFrame.btnInsertRowClick(Sender: TObject);
begin
  if (not FEditable) or (FResult = nil) or (FNewRowIndex >= 0) then
    Exit;
  CommitPendingCellEdit;
  FNewRowIndex := FResult.InsertEmptyRow;
  RefreshRowCount;
  grdResults.Row := FNewRowIndex + 1;
  grdResults.Col := 0;
  grdResults.Invalidate;
  UpdateEditButtonsState;
  grdResults.SetFocus;
end;

procedure TQueryResultGridFrame.btnSaveNewRowClick(Sender: TObject);
var
  Err: string;
begin
  if (not FEditable) or (FResult = nil) or (FNewRowIndex < 0) then
    Exit;
  if grdResults.EditorMode then
    grdResults.EditorMode := False;
  CommitPendingCellEdit;

  if Assigned(FOnInsertRow) then
  begin
    if FOnInsertRow(FResult.GetRow(FNewRowIndex), Err) then
    begin
      FNewRowIndex := -1;
      grdResults.Invalidate;
      UpdateEditButtonsState;
      UpdateSummaryText;
    end
    else
      MessageDlg('Erro ao Inserir Linha', Err, mtError, [mbOK], 0);
  end;
end;

procedure TQueryResultGridFrame.btnDeleteRowClick(Sender: TObject);
var
  RowIdx: Integer;
  Err: string;
begin
  RowIdx := DataRowIndexForGridRow(grdResults.Row);
  if (not FEditable) or (FResult = nil) or (RowIdx < 0) or (RowIdx >= FResult.RowCount) then
    Exit;

  if RowIdx = FNewRowIndex then
  begin
    FHasPendingEdit := False;
    FResult.DeleteRow(RowIdx);
    FNewRowIndex := -1;
    RefreshRowCount;
    grdResults.Invalidate;
    UpdateEditButtonsState;
    Exit;
  end;

  if MessageDlg('Confirmar Exclusão', 'Deseja excluir a linha selecionada (poderá confirmar com Commit ou desfazer com Rollback)?',
    mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;

  if Assigned(FOnDeleteRow) then
  begin
    if FOnDeleteRow(FResult.GetRow(RowIdx), Err) then
    begin
      FResult.DeleteRow(RowIdx);
      if FNewRowIndex > RowIdx then
        Dec(FNewRowIndex);
      RefreshRowCount;
      grdResults.Invalidate;
      UpdateEditButtonsState;
    end
    else
      MessageDlg('Erro ao Excluir Linha', Err, mtError, [mbOK], 0);
  end;
end;

procedure TQueryResultGridFrame.btnSetNullClick(Sender: TObject);
var
  RowIdx, ColIdx: Integer;
  OldRow: TQueryRow;
  Err: string;
begin
  RowIdx := DataRowIndexForGridRow(grdResults.Row);
  if (not FEditable) or (FResult = nil) or (RowIdx < 0) then
    Exit;
  ColIdx := grdResults.Col;
  if (RowIdx < 0) or (RowIdx >= FResult.RowCount) or (ColIdx < 0) or (ColIdx >= FResult.ColumnCount) then
    Exit;

  if grdResults.EditorMode then
    grdResults.EditorMode := False;
  FHasPendingEdit := False;

  if RowIdx = FNewRowIndex then
  begin
    FResult.UpdateCell(RowIdx, ColIdx, True, '');
    grdResults.Invalidate;
    RecalculateSummaryFooter;
    Exit;
  end;

  OldRow := FResult.GetRow(RowIdx);
  if Assigned(FOnUpdateCell) then
  begin
    if FOnUpdateCell(RowIdx, ColIdx, OldRow, True, '', Err) then
    begin
      FResult.UpdateCell(RowIdx, ColIdx, True, '');
      grdResults.Invalidate;
      RecalculateSummaryFooter;
    end
    else
      MessageDlg('Erro ao Definir NULL', Err, mtError, [mbOK], 0);
  end;
end;

procedure TQueryResultGridFrame.miCopyCellClick(Sender: TObject);
begin
  CopySelectedCell;
end;

procedure TQueryResultGridFrame.miCopySelectionClick(Sender: TObject);
begin
  CopySelectedRange;
end;

procedure TQueryResultGridFrame.miCopyRowClick(Sender: TObject);
begin
  CopyCurrentRow(False);
end;

procedure TQueryResultGridFrame.miCopyRowWithHeaderClick(Sender: TObject);
begin
  CopyCurrentRow(True);
end;

procedure TQueryResultGridFrame.miCopyColNameClick(Sender: TObject);
begin
  CopyCurrentColumnName;
end;

procedure TQueryResultGridFrame.miExportCsvClick(Sender: TObject);
begin
  ExportToCsv;
end;

function TQueryResultGridFrame.EscapeCsvField(const AValue: string): string;
begin
  if (Pos(';', AValue) > 0) or (Pos('"', AValue) > 0) or
     (Pos(#10, AValue) > 0) or (Pos(#13, AValue) > 0) then
    Result := '"' + StringReplace(AValue, '"', '""', [rfReplaceAll]) + '"'
  else
    Result := AValue;
end;

function TQueryResultGridFrame.CanExportCsv: Boolean;
begin
  Result := FExportEnabled and (FResult <> nil) and FResult.HasResultSet and (FResult.RowCount > 0);
end;

function TQueryResultGridFrame.ExportToCsv: Boolean;
const
  BUF_FLUSH_BYTES = 65536;
  UTF8_BOM: string = #$EF#$BB#$BF;
var
  FS: TFileStream;
  I, R, C: Integer;
  Buf, Line, Ext, OutText: string;
  Row: TQueryRow;
  AllIndices: TIntegerDynArray;

  procedure FlushBuf(var ABuf: string);
  begin
    if ABuf <> '' then
    begin
      FS.WriteBuffer(ABuf[1], Length(ABuf));
      ABuf := '';
    end;
  end;

begin
  Result := False;
  if not CanExportCsv then
    Exit;

  if not dlgSaveCsv.Execute then
    Exit;

  if FResult.HasMoreRows then
  begin
    Screen.Cursor := crHourGlass;
    try
      FResult.FetchAll;
      RefreshRowCount;
    finally
      Screen.Cursor := crDefault;
    end;
  end;

  Ext := LowerCase(ExtractFileExt(dlgSaveCsv.FileName));
  if (Ext = '.sql') or (Ext = '.json') or (Ext = '.md') or (Ext = '.html') or (Ext = '.htm') then
  begin
    AllIndices := CollectTargetDataRowIndices(True);
    if Ext = '.sql' then
    begin
      if dlgSaveCsv.FilterIndex = 3 then
        OutText := BuildUpdateSqlForRows(AllIndices)
      else if dlgSaveCsv.FilterIndex = 4 then
        OutText := BuildUpsertSqlForRows(AllIndices)
      else
        OutText := BuildInsertSqlForRows(AllIndices);
    end
    else if Ext = '.json' then
      OutText := BuildJsonForRows(AllIndices)
    else if Ext = '.md' then
      OutText := BuildMarkdownForRows(AllIndices)
    else
      OutText := BuildHtmlForRows(AllIndices);

    FS := TFileStream.Create(dlgSaveCsv.FileName, fmCreate);
    try
      if OutText <> '' then
        FS.WriteBuffer(OutText[1], Length(OutText));
    finally
      FS.Free;
    end;
    Result := True;
    if Assigned(FOnExportedCsv) then
      FOnExportedCsv(Self, dlgSaveCsv.FileName);
    Exit;
  end;

  FS := TFileStream.Create(dlgSaveCsv.FileName, fmCreate);
  try
    Buf := UTF8_BOM;
    Line := '';
    for C := 0 to FResult.ColumnCount - 1 do
    begin
      if C > 0 then
        Line := Line + ';';
      Line := Line + EscapeCsvField(FResult.GetColumn(C).Name);
    end;
    Buf := Buf + Line + LineEnding;

    for I := 0 to VisibleDataRowCount - 1 do
    begin
      if FFilterActive then
        R := FFilteredRowIndices[I]
      else
        R := I;
      Row := FResult.GetRow(R);
      Line := '';
      for C := 0 to FResult.ColumnCount - 1 do
      begin
        if C > 0 then
          Line := Line + ';';
        if (C < Length(Row)) and (not Row[C].IsNull) then
          Line := Line + EscapeCsvField(Row[C].AsText);
      end;
      Buf := Buf + Line + LineEnding;
      if Length(Buf) >= BUF_FLUSH_BYTES then
        FlushBuf(Buf);
    end;
    FlushBuf(Buf);
    Result := True;
    if Assigned(FOnExportedCsv) then
      FOnExportedCsv(Self, dlgSaveCsv.FileName);
  finally
    FS.Free;
  end;
end;

function TQueryResultGridFrame.DataRowIndexForGridRow(const AGridRow: Integer): Integer;
var
  RawIdx: Integer;
begin
  RawIdx := AGridRow - 1;
  if (RawIdx < 0) or (FResult = nil) then
    Exit(-1);
  if FFilterActive then
  begin
    if RawIdx <= High(FFilteredRowIndices) then
      Result := FFilteredRowIndices[RawIdx]
    else
      Result := -1;
  end
  else
  begin
    if RawIdx < FResult.RowCount then
      Result := RawIdx
    else
      Result := -1;
  end;
end;

function TQueryResultGridFrame.VisibleDataRowCount: Integer;
begin
  if FResult = nil then
    Result := 0
  else if FFilterActive then
    Result := Length(FFilteredRowIndices)
  else
    Result := FResult.RowCount;
end;

procedure TQueryResultGridFrame.ApplyQuickFilter;
var
  FilterLower: string;
  R, C, MatchCount, Cap: Integer;
  Row: TQueryRow;
  Matched: Boolean;
begin
  if (FResult = nil) or (not FResult.HasResultSet) or (FResult.ColumnCount = 0) then
  begin
    FFilterActive := False;
    SetLength(FFilteredRowIndices, 0);
    grdResults.RowCount := 1;
    RecalculateSummaryFooter;
    UpdateSummaryText;
    UpdateSidePanelContent;
    UpdateNavigationButtonsState;
    Exit;
  end;

  if edtQuickFilter <> nil then
    FilterLower := LowerCase(Trim(edtQuickFilter.Text))
  else
    FilterLower := '';

  if FilterLower = '' then
  begin
    FFilterActive := False;
    SetLength(FFilteredRowIndices, 0);
    grdResults.RowCount := Max(1, FResult.RowCount + 1);
    grdResults.FixedRows := 1;
    grdResults.Invalidate;
    RecalculateSummaryFooter;
    UpdateSummaryText;
    UpdateSidePanelContent;
    UpdateEditButtonsState;
    UpdateNavigationButtonsState;
    Exit;
  end;

  FFilterActive := True;
  MatchCount := 0;
  Cap := 64;
  SetLength(FFilteredRowIndices, Cap);
  for R := 0 to FResult.RowCount - 1 do
  begin
    Row := FResult.GetRow(R);
    Matched := False;
    for C := 0 to FResult.ColumnCount - 1 do
    begin
      if (C < Length(Row)) and (not Row[C].IsNull) then
      begin
        if Pos(FilterLower, LowerCase(Row[C].AsText)) > 0 then
        begin
          Matched := True;
          Break;
        end;
      end
      else if Pos(FilterLower, '(null)') > 0 then
      begin
        Matched := True;
        Break;
      end;
    end;
    if Matched then
    begin
      if MatchCount >= Cap then
      begin
        Cap := Cap * 2;
        SetLength(FFilteredRowIndices, Cap);
      end;
      FFilteredRowIndices[MatchCount] := R;
      Inc(MatchCount);
    end;
  end;
  SetLength(FFilteredRowIndices, MatchCount);
  grdResults.RowCount := Max(1, MatchCount + 1);
  grdResults.FixedRows := 1;
  grdResults.Invalidate;
  RecalculateSummaryFooter;
  UpdateSummaryText;
  UpdateSidePanelContent;
  UpdateEditButtonsState;
  UpdateNavigationButtonsState;
end;

procedure TQueryResultGridFrame.edtQuickFilterChange(Sender: TObject);
begin
  if not FUpdatingFilterUI then
    ApplyQuickFilter;
end;

procedure TQueryResultGridFrame.edtQuickFilterKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    btnClearFilterClick(nil);
    if grdResults.CanFocus then
      grdResults.SetFocus;
  end;
end;

procedure TQueryResultGridFrame.btnClearFilterClick(Sender: TObject);
begin
  if edtQuickFilter <> nil then
    edtQuickFilter.Text := '';
  ApplyQuickFilter;
end;

procedure TQueryResultGridFrame.OpenSidePanel(const AShowRecordView: Boolean);
begin
  if (pnlSide = nil) or (splSide = nil) or (pgSide = nil) then
    Exit;
  if not pnlSide.Visible then
  begin
    pnlSide.Visible := True;
    splSide.Visible := True;
    splSide.Left := pnlSide.Left - 1;
  end;
  if AShowRecordView then
    pgSide.ActivePage := tsRecordView
  else
    pgSide.ActivePage := tsInspector;
  UpdateSidePanelContent;
end;

procedure TQueryResultGridFrame.btnToggleInspectorClick(Sender: TObject);
begin
  if (pnlSide <> nil) and pnlSide.Visible and (pgSide.ActivePage = tsInspector) then
    btnCloseSideClick(nil)
  else
    OpenSidePanel(False);
end;

procedure TQueryResultGridFrame.btnToggleRecordViewClick(Sender: TObject);
begin
  if (pnlSide <> nil) and pnlSide.Visible and (pgSide.ActivePage = tsRecordView) then
    btnCloseSideClick(nil)
  else
    OpenSidePanel(True);
end;

procedure TQueryResultGridFrame.btnCloseSideClick(Sender: TObject);
begin
  if splSide <> nil then
    splSide.Visible := False;
  if pnlSide <> nil then
    pnlSide.Visible := False;
end;

function TQueryResultGridFrame.TryFormatJsonText(const AText: string; out AFormatted: string): Boolean;
var
  Trimmed: string;
  Data: TJSONData;
begin
  Result := False;
  AFormatted := AText;
  Trimmed := Trim(AText);
  if (Trimmed = '') or (not (Trimmed[1] in ['{', '['])) then
    Exit;
  try
    Data := GetJSON(Trimmed);
    if Data <> nil then
    begin
      try
        AFormatted := Data.FormatJSON([], 2);
        Result := True;
      finally
        Data.Free;
      end;
    end;
  except
    Result := False;
  end;
end;

procedure TQueryResultGridFrame.btnFormatJsonClick(Sender: TObject);
var
  Pretty: string;
begin
  if memInspector = nil then
    Exit;
  if TryFormatJsonText(memInspector.Lines.Text, Pretty) then
    memInspector.Lines.Text := Pretty;
end;

procedure TQueryResultGridFrame.btnCopyInspectorClick(Sender: TObject);
begin
  if memInspector <> nil then
    Clipboard.AsText := memInspector.Lines.Text;
end;

procedure TQueryResultGridFrame.UpdateSidePanelContent;
var
  DataIdx, C, ColIdx: Integer;
  Row: TQueryRow;
  ColInfo: TQueryColumn;
  RawText, PrettyText: string;
begin
  if (pnlSide = nil) or (not pnlSide.Visible) then
    Exit;

  if (FResult = nil) or (not FResult.HasResultSet) or (FResult.ColumnCount = 0) then
  begin
    if lblInspectorMeta <> nil then
      lblInspectorMeta.Caption := 'Célula: (sem dados)';
    if memInspector <> nil then
      memInspector.Clear;
    if grdRecordView <> nil then
      grdRecordView.RowCount := 1;
    Exit;
  end;

  DataIdx := DataRowIndexForGridRow(grdResults.Row);
  ColIdx := grdResults.Col;
  if (DataIdx < 0) or (DataIdx >= FResult.RowCount) then
  begin
    if memInspector <> nil then
      memInspector.Clear;
    if grdRecordView <> nil then
      grdRecordView.RowCount := 1;
    Exit;
  end;

  Row := FResult.GetRow(DataIdx);

  if (ColIdx >= 0) and (ColIdx < FResult.ColumnCount) and (memInspector <> nil) then
  begin
    ColInfo := FResult.GetColumn(ColIdx);
    if (ColIdx >= Length(Row)) or Row[ColIdx].IsNull then
    begin
      if lblInspectorMeta <> nil then
        lblInspectorMeta.Caption := Format('%s (%s) — NULL', [ColInfo.Name, ColInfo.DataTypeName]);
      memInspector.Lines.Text := '(NULL)';
    end
    else
    begin
      RawText := Row[ColIdx].AsText;
      if lblInspectorMeta <> nil then
        lblInspectorMeta.Caption := Format('%s (%s) — %d chars', [ColInfo.Name, ColInfo.DataTypeName, Length(RawText)]);
      if TryFormatJsonText(RawText, PrettyText) then
        memInspector.Lines.Text := PrettyText
      else
        memInspector.Lines.Text := RawText;
    end;
  end;

  if grdRecordView <> nil then
  begin
    grdRecordView.RowCount := FResult.ColumnCount + 1;
    for C := 0 to FResult.ColumnCount - 1 do
    begin
      ColInfo := FResult.GetColumn(C);
      grdRecordView.Cells[0, C + 1] := ColInfo.Name;
      grdRecordView.Cells[1, C + 1] := ColInfo.DataTypeName;
      if (C >= Length(Row)) or Row[C].IsNull then
        grdRecordView.Cells[2, C + 1] := '(NULL)'
      else
        grdRecordView.Cells[2, C + 1] := Row[C].AsText;
    end;
  end;
end;

procedure TQueryResultGridFrame.grdResultsSelection(Sender: TObject; aCol, aRow: Integer);
begin
  if (FMatchedColumnIndex >= 0) and (aCol <> FMatchedColumnIndex) and
     ((edtFindColumn = nil) or (not edtFindColumn.Focused)) then
  begin
    FMatchedColumnIndex := -1;
    grdResults.Invalidate;
  end;
  UpdateEditButtonsState;
  UpdateSidePanelContent;
  UpdateSummaryText;
end;

function TQueryResultGridFrame.BuildSelectionAggregationSuffix: string;
const
  MAX_AGG_CELLS = 20000;
var
  Sel: TGridRect;
  MinR, MaxR, MinC, MaxC, R, C, DataIdx, CellCount, NumCount: Integer;
  SumVal, MinVal, MaxVal, CurVal: Double;
  CellStr, NormStr: string;
  Row: TQueryRow;
  InvFmt: TFormatSettings;

  function TryParseGridNumber(const AStr: string; out AVal: Double): Boolean;
  var
    S: string;
    DotPos, CommaPos: Integer;
  begin
    S := Trim(AStr);
    if S = '' then
      Exit(False);
    DotPos := Pos('.', S);
    CommaPos := Pos(',', S);
    if (CommaPos > 0) and (DotPos = 0) then
      NormStr := StringReplace(S, ',', '.', [rfReplaceAll])
    else if (CommaPos > 0) and (DotPos > 0) then
    begin
      if CommaPos > DotPos then
        NormStr := StringReplace(StringReplace(S, '.', '', [rfReplaceAll]), ',', '.', [rfReplaceAll])
      else
        NormStr := StringReplace(S, ',', '', [rfReplaceAll]);
    end
    else
      NormStr := S;
    Result := TryStrToFloat(NormStr, AVal, InvFmt);
  end;

begin
  Result := '';
  if (FResult = nil) or (not FResult.HasResultSet) or (FResult.ColumnCount = 0) then
    Exit;

  Sel := grdResults.Selection;
  if (Sel.Left = Sel.Right) and (Sel.Top = Sel.Bottom) then
    Exit;

  MinR := Max(1, Min(Sel.Top, Sel.Bottom));
  MaxR := Min(VisibleDataRowCount, Max(Sel.Top, Sel.Bottom));
  MinC := Max(0, Min(Sel.Left, Sel.Right));
  MaxC := Min(FResult.ColumnCount - 1, Max(Sel.Left, Sel.Right));
  if (MinR > MaxR) or (MinC > MaxC) then
    Exit;

  if Int64(MaxR - MinR + 1) * Int64(MaxC - MinC + 1) > MAX_AGG_CELLS then
    Exit(Format(' | Sel: %d células', [(MaxR - MinR + 1) * (MaxC - MinC + 1)]));

  InvFmt := DefaultFormatSettings;
  InvFmt.DecimalSeparator := '.';
  CellCount := 0;
  NumCount := 0;
  SumVal := 0;
  MinVal := 0;
  MaxVal := 0;

  for R := MinR to MaxR do
  begin
    DataIdx := DataRowIndexForGridRow(R);
    if (DataIdx < 0) or (DataIdx >= FResult.RowCount) then
      Continue;
    Row := FResult.GetRow(DataIdx);
    for C := MinC to MaxC do
    begin
      Inc(CellCount);
      if (C < Length(Row)) and (not Row[C].IsNull) then
      begin
        CellStr := Row[C].AsText;
        if TryParseGridNumber(CellStr, CurVal) then
        begin
          if NumCount = 0 then
          begin
            MinVal := CurVal;
            MaxVal := CurVal;
          end
          else
          begin
            if CurVal < MinVal then
              MinVal := CurVal;
            if CurVal > MaxVal then
              MaxVal := CurVal;
          end;
          SumVal := SumVal + CurVal;
          Inc(NumCount);
        end;
      end;
    end;
  end;

  if NumCount > 0 then
    Result := Format(' | Sel: %d | Soma: %g | Média: %g | Mín: %g | Máx: %g',
      [CellCount, SumVal, SumVal / NumCount, MinVal, MaxVal])
  else if CellCount > 1 then
    Result := Format(' | Sel: %d células', [CellCount]);
end;

function TQueryResultGridFrame.CollectTargetDataRowIndices(const AAllVisible: Boolean): TIntegerDynArray;
var
  Sel: TGridRect;
  MinR, MaxR, R, DataIdx, Count: Integer;
begin
  SetLength(Result, 0);
  if (FResult = nil) or (not FResult.HasResultSet) or (VisibleDataRowCount = 0) then
    Exit;

  if AAllVisible then
  begin
    SetLength(Result, VisibleDataRowCount);
    for R := 0 to VisibleDataRowCount - 1 do
    begin
      if FFilterActive then
        Result[R] := FFilteredRowIndices[R]
      else
        Result[R] := R;
    end;
    Exit;
  end;

  Sel := grdResults.Selection;
  if Sel.Top = Sel.Bottom then
    Exit(CollectTargetDataRowIndices(True));

  MinR := Max(1, Min(Sel.Top, Sel.Bottom));
  MaxR := Min(VisibleDataRowCount, Max(Sel.Top, Sel.Bottom));
  if MinR > MaxR then
    Exit(CollectTargetDataRowIndices(True));

  SetLength(Result, MaxR - MinR + 1);
  Count := 0;
  for R := MinR to MaxR do
  begin
    DataIdx := DataRowIndexForGridRow(R);
    if DataIdx >= 0 then
    begin
      Result[Count] := DataIdx;
      Inc(Count);
    end;
  end;
  SetLength(Result, Count);
end;

function TQueryResultGridFrame.FormatCellSqlValue(const AColIndex: Integer; const ARow: TQueryRow): string;
var
  ValTxt, UpperType: string;
  InvFmt: TFormatSettings;
  DummyNum: Double;
begin
  if (FResult = nil) or (AColIndex < 0) or (AColIndex >= FResult.ColumnCount) or
     (AColIndex >= Length(ARow)) or ARow[AColIndex].IsNull then
    Exit('NULL');

  InvFmt := DefaultFormatSettings;
  InvFmt.DecimalSeparator := '.';
  ValTxt := ARow[AColIndex].AsText;
  UpperType := UpperCase(FResult.GetColumn(AColIndex).DataTypeName);
  if ((Pos('INT', UpperType) > 0) or (Pos('NUM', UpperType) > 0) or
      (Pos('DEC', UpperType) > 0) or (Pos('FLOAT', UpperType) > 0) or
      (Pos('DOUBLE', UpperType) > 0)) and
     TryStrToFloat(StringReplace(Trim(ValTxt), ',', '.', []), DummyNum, InvFmt) then
    Result := StringReplace(Trim(ValTxt), ',', '.', [])
  else
    Result := '''' + StringReplace(ValTxt, '''', '''''', [rfReplaceAll]) + '''';
end;

function TQueryResultGridFrame.BuildCsvForRows(const ARowIndices: array of Integer): string;
var
  SB: TStringList;
  I, C: Integer;
  Line: string;
  Row: TQueryRow;
begin
  Result := '';
  if (FResult = nil) or (FResult.ColumnCount = 0) or (Length(ARowIndices) = 0) then
    Exit;

  SB := TStringList.Create;
  try
    Line := '';
    for C := 0 to FResult.ColumnCount - 1 do
    begin
      if C > 0 then
        Line := Line + ';';
      Line := Line + EscapeCsvField(FResult.GetColumn(C).Name);
    end;
    SB.Add(Line);

    for I := 0 to High(ARowIndices) do
    begin
      Row := FResult.GetRow(ARowIndices[I]);
      Line := '';
      for C := 0 to FResult.ColumnCount - 1 do
      begin
        if C > 0 then
          Line := Line + ';';
        if (C < Length(Row)) and (not Row[C].IsNull) then
          Line := Line + EscapeCsvField(Row[C].AsText);
      end;
      SB.Add(Line);
    end;
    Result := SB.Text;
  finally
    SB.Free;
  end;
end;

function TQueryResultGridFrame.BuildInsertSqlForRows(const ARowIndices: array of Integer): string;
var
  SB: TStringList;
  TblName, ColsStr, ValsStr: string;
  I, C: Integer;
  Row: TQueryRow;
begin
  Result := '';
  if (FResult = nil) or (FResult.ColumnCount = 0) or (Length(ARowIndices) = 0) then
    Exit;

  TblName := Trim(FEditableTableName);
  if TblName = '' then
    TblName := 'TABELA_DESTINO';

  ColsStr := '';
  for C := 0 to FResult.ColumnCount - 1 do
  begin
    if C > 0 then
      ColsStr := ColsStr + ', ';
    ColsStr := ColsStr + FResult.GetColumn(C).Name;
  end;

  SB := TStringList.Create;
  try
    for I := 0 to High(ARowIndices) do
    begin
      Row := FResult.GetRow(ARowIndices[I]);
      ValsStr := '';
      for C := 0 to FResult.ColumnCount - 1 do
      begin
        if C > 0 then
          ValsStr := ValsStr + ', ';
        ValsStr := ValsStr + FormatCellSqlValue(C, Row);
      end;
      SB.Add(Format('INSERT INTO %s (%s) VALUES (%s);', [TblName, ColsStr, ValsStr]));
    end;
    Result := SB.Text;
  finally
    SB.Free;
  end;
end;

function TQueryResultGridFrame.BuildUpdateSqlForRows(const ARowIndices: array of Integer): string;
var
  SB: TStringList;
  TblName, KeyCol, SetStr, WhereStr: string;
  I, C, StartCol: Integer;
  Row: TQueryRow;
begin
  Result := '';
  if (FResult = nil) or (FResult.ColumnCount = 0) or (Length(ARowIndices) = 0) then
    Exit;

  TblName := Trim(FEditableTableName);
  if TblName = '' then
    TblName := 'TABELA_DESTINO';
  KeyCol := FResult.GetColumn(0).Name;
  if FResult.ColumnCount > 1 then
    StartCol := 1
  else
    StartCol := 0;

  SB := TStringList.Create;
  try
    for I := 0 to High(ARowIndices) do
    begin
      Row := FResult.GetRow(ARowIndices[I]);
      SetStr := '';
      for C := StartCol to FResult.ColumnCount - 1 do
      begin
        if SetStr <> '' then
          SetStr := SetStr + ', ';
        SetStr := SetStr + FResult.GetColumn(C).Name + ' = ' + FormatCellSqlValue(C, Row);
      end;
      if (0 >= Length(Row)) or Row[0].IsNull then
        WhereStr := KeyCol + ' IS NULL'
      else
        WhereStr := KeyCol + ' = ' + FormatCellSqlValue(0, Row);
      SB.Add(Format('UPDATE %s SET %s WHERE %s;', [TblName, SetStr, WhereStr]));
    end;
    Result := SB.Text;
  finally
    SB.Free;
  end;
end;

function TQueryResultGridFrame.BuildUpsertSqlForRows(const ARowIndices: array of Integer): string;
var
  SB: TStringList;
  TblName, KeyCol, ColsStr, ValsStr: string;
  I, C: Integer;
  Row: TQueryRow;
begin
  Result := '';
  if (FResult = nil) or (FResult.ColumnCount = 0) or (Length(ARowIndices) = 0) then
    Exit;

  TblName := Trim(FEditableTableName);
  if TblName = '' then
    TblName := 'TABELA_DESTINO';
  KeyCol := FResult.GetColumn(0).Name;

  ColsStr := '';
  for C := 0 to FResult.ColumnCount - 1 do
  begin
    if C > 0 then
      ColsStr := ColsStr + ', ';
    ColsStr := ColsStr + FResult.GetColumn(C).Name;
  end;

  SB := TStringList.Create;
  try
    for I := 0 to High(ARowIndices) do
    begin
      Row := FResult.GetRow(ARowIndices[I]);
      ValsStr := '';
      for C := 0 to FResult.ColumnCount - 1 do
      begin
        if C > 0 then
          ValsStr := ValsStr + ', ';
        ValsStr := ValsStr + FormatCellSqlValue(C, Row);
      end;
      SB.Add(Format('UPDATE OR INSERT INTO %s (%s) VALUES (%s) MATCHING (%s);',
        [TblName, ColsStr, ValsStr, KeyCol]));
    end;
    Result := SB.Text;
  finally
    SB.Free;
  end;
end;

function TQueryResultGridFrame.BuildJsonForRows(const ARowIndices: array of Integer): string;
var
  Arr: TJSONArray;
  Obj: TJSONObject;
  I, C: Integer;
  Row: TQueryRow;
  ColName: string;
begin
  Result := '[]';
  if (FResult = nil) or (FResult.ColumnCount = 0) or (Length(ARowIndices) = 0) then
    Exit;

  Arr := TJSONArray.Create;
  try
    for I := 0 to High(ARowIndices) do
    begin
      Row := FResult.GetRow(ARowIndices[I]);
      Obj := TJSONObject.Create;
      for C := 0 to FResult.ColumnCount - 1 do
      begin
        ColName := FResult.GetColumn(C).Name;
        if (C >= Length(Row)) or Row[C].IsNull then
          Obj.Add(ColName, TJSONNull.Create)
        else
          Obj.Add(ColName, Row[C].AsText);
      end;
      Arr.Add(Obj);
    end;
    Result := Arr.FormatJSON([], 2);
  finally
    Arr.Free;
  end;
end;

function TQueryResultGridFrame.BuildMarkdownForRows(const ARowIndices: array of Integer): string;
var
  SB: TStringList;
  I, C: Integer;
  Line, SepLine, CellTxt: string;
  Row: TQueryRow;
begin
  Result := '';
  if (FResult = nil) or (FResult.ColumnCount = 0) or (Length(ARowIndices) = 0) then
    Exit;

  SB := TStringList.Create;
  try
    Line := '|';
    SepLine := '|';
    for C := 0 to FResult.ColumnCount - 1 do
    begin
      Line := Line + ' ' + StringReplace(FResult.GetColumn(C).Name, '|', '\|', [rfReplaceAll]) + ' |';
      SepLine := SepLine + ' --- |';
    end;
    SB.Add(Line);
    SB.Add(SepLine);

    for I := 0 to High(ARowIndices) do
    begin
      Row := FResult.GetRow(ARowIndices[I]);
      Line := '|';
      for C := 0 to FResult.ColumnCount - 1 do
      begin
        if (C >= Length(Row)) or Row[C].IsNull then
          CellTxt := 'NULL'
        else
        begin
          CellTxt := StringReplace(Row[C].AsText, '|', '\|', [rfReplaceAll]);
          CellTxt := StringReplace(CellTxt, #13#10, ' ', [rfReplaceAll]);
          CellTxt := StringReplace(CellTxt, #10, ' ', [rfReplaceAll]);
        end;
        Line := Line + ' ' + CellTxt + ' |';
      end;
      SB.Add(Line);
    end;
    Result := SB.Text;
  finally
    SB.Free;
  end;
end;

function TQueryResultGridFrame.BuildHtmlForRows(const ARowIndices: array of Integer): string;
var
  SB: TStringList;
  I, C: Integer;
  Line, CellTxt: string;
  Row: TQueryRow;

  function HtmlEsc(const S: string): string;
  begin
    Result := StringReplace(S, '&', '&amp;', [rfReplaceAll]);
    Result := StringReplace(Result, '<', '&lt;', [rfReplaceAll]);
    Result := StringReplace(Result, '>', '&gt;', [rfReplaceAll]);
  end;

begin
  Result := '';
  if (FResult = nil) or (FResult.ColumnCount = 0) then
    Exit;

  SB := TStringList.Create;
  try
    SB.Add('<!DOCTYPE html><html><head><meta charset="utf-8"><style>table{border-collapse:collapse;font-family:sans-serif;font-size:12px}th,td{border:1px solid #ccc;padding:4px 8px}th{background:#f0f4f8}</style></head><body><table>');
    Line := '<tr>';
    for C := 0 to FResult.ColumnCount - 1 do
      Line := Line + '<th>' + HtmlEsc(FResult.GetColumn(C).Name) + '</th>';
    Line := Line + '</tr>';
    SB.Add(Line);

    for I := 0 to High(ARowIndices) do
    begin
      Row := FResult.GetRow(ARowIndices[I]);
      Line := '<tr>';
      for C := 0 to FResult.ColumnCount - 1 do
      begin
        if (C >= Length(Row)) or Row[C].IsNull then
          CellTxt := '<i>NULL</i>'
        else
          CellTxt := HtmlEsc(Row[C].AsText);
        Line := Line + '<td>' + CellTxt + '</td>';
      end;
      Line := Line + '</tr>';
      SB.Add(Line);
    end;
    SB.Add('</table></body></html>');
    Result := SB.Text;
  finally
    SB.Free;
  end;
end;

procedure TQueryResultGridFrame.miFilterByCellClick(Sender: TObject);
var
  DataIdx: Integer;
  Row: TQueryRow;
begin
  if (FResult = nil) or (edtQuickFilter = nil) then
    Exit;
  DataIdx := DataRowIndexForGridRow(grdResults.Row);
  if (DataIdx < 0) or (grdResults.Col < 0) or (grdResults.Col >= FResult.ColumnCount) then
    Exit;

  if pnlTopTools <> nil then
    pnlTopTools.Visible := True;
  Row := FResult.GetRow(DataIdx);
  if (grdResults.Col >= Length(Row)) or Row[grdResults.Col].IsNull then
    edtQuickFilter.Text := '(NULL)'
  else
    edtQuickFilter.Text := Row[grdResults.Col].AsText;
end;

procedure TQueryResultGridFrame.miQuickSearchClick(Sender: TObject);
begin
  if pnlTopTools <> nil then
    pnlTopTools.Visible := True;
  if (edtQuickFilter <> nil) and edtQuickFilter.CanFocus then
  begin
    edtQuickFilter.SetFocus;
    edtQuickFilter.SelectAll;
  end;
end;

procedure TQueryResultGridFrame.miClearFilterClick(Sender: TObject);
begin
  btnClearFilterClick(nil);
end;

procedure TQueryResultGridFrame.miInspectCellClick(Sender: TObject);
begin
  OpenSidePanel(False);
end;

procedure TQueryResultGridFrame.miRecordViewClick(Sender: TObject);
begin
  OpenSidePanel(True);
end;

function TQueryResultGridFrame.CollectSingleRecordIndex: TIntegerDynArray;
var
  DataIdx: Integer;
begin
  SetLength(Result, 0);
  DataIdx := DataRowIndexForGridRow(grdResults.Row);
  if DataIdx >= 0 then
  begin
    SetLength(Result, 1);
    Result[0] := DataIdx;
  end;
end;

function TQueryResultGridFrame.CollectAllQueryRowIndices: TIntegerDynArray;
begin
  SetLength(Result, 0);
  if (FResult = nil) or (not FResult.HasResultSet) or (FResult.ColumnCount = 0) then
    Exit;

  if FResult.HasMoreRows then
  begin
    Screen.Cursor := crHourGlass;
    try
      FResult.FetchAll;
      RefreshRowCount;
    finally
      Screen.Cursor := crDefault;
    end;
  end;
  Result := CollectTargetDataRowIndices(True);
end;

procedure TQueryResultGridFrame.miRecCsvClick(Sender: TObject);
var
  Indices: TIntegerDynArray;
begin
  Indices := CollectSingleRecordIndex;
  if Length(Indices) > 0 then
    Clipboard.AsText := BuildCsvForRows(Indices);
end;

procedure TQueryResultGridFrame.miRecInsertClick(Sender: TObject);
var
  Indices: TIntegerDynArray;
begin
  Indices := CollectSingleRecordIndex;
  if Length(Indices) > 0 then
    Clipboard.AsText := BuildInsertSqlForRows(Indices);
end;

procedure TQueryResultGridFrame.miRecUpdateClick(Sender: TObject);
var
  Indices: TIntegerDynArray;
begin
  Indices := CollectSingleRecordIndex;
  if Length(Indices) > 0 then
    Clipboard.AsText := BuildUpdateSqlForRows(Indices);
end;

procedure TQueryResultGridFrame.miRecUpsertClick(Sender: TObject);
var
  Indices: TIntegerDynArray;
begin
  Indices := CollectSingleRecordIndex;
  if Length(Indices) > 0 then
    Clipboard.AsText := BuildUpsertSqlForRows(Indices);
end;

procedure TQueryResultGridFrame.miRecJsonClick(Sender: TObject);
var
  Indices: TIntegerDynArray;
begin
  Indices := CollectSingleRecordIndex;
  if Length(Indices) > 0 then
    Clipboard.AsText := BuildJsonForRows(Indices);
end;

procedure TQueryResultGridFrame.miRecMarkdownClick(Sender: TObject);
var
  Indices: TIntegerDynArray;
begin
  Indices := CollectSingleRecordIndex;
  if Length(Indices) > 0 then
    Clipboard.AsText := BuildMarkdownForRows(Indices);
end;

procedure TQueryResultGridFrame.miCopyAllCsvClick(Sender: TObject);
var
  Indices: TIntegerDynArray;
begin
  Indices := CollectAllQueryRowIndices;
  if Length(Indices) > 0 then
    Clipboard.AsText := BuildCsvForRows(Indices);
end;

procedure TQueryResultGridFrame.miAllInsertClick(Sender: TObject);
var
  Indices: TIntegerDynArray;
begin
  Indices := CollectAllQueryRowIndices;
  if Length(Indices) > 0 then
    Clipboard.AsText := BuildInsertSqlForRows(Indices);
end;

procedure TQueryResultGridFrame.miAllUpdateClick(Sender: TObject);
var
  Indices: TIntegerDynArray;
begin
  Indices := CollectAllQueryRowIndices;
  if Length(Indices) > 0 then
    Clipboard.AsText := BuildUpdateSqlForRows(Indices);
end;

procedure TQueryResultGridFrame.miAllUpsertClick(Sender: TObject);
var
  Indices: TIntegerDynArray;
begin
  Indices := CollectAllQueryRowIndices;
  if Length(Indices) > 0 then
    Clipboard.AsText := BuildUpsertSqlForRows(Indices);
end;

procedure TQueryResultGridFrame.miAllJsonClick(Sender: TObject);
var
  Indices: TIntegerDynArray;
begin
  Indices := CollectAllQueryRowIndices;
  if Length(Indices) > 0 then
    Clipboard.AsText := BuildJsonForRows(Indices);
end;

procedure TQueryResultGridFrame.miAllMarkdownClick(Sender: TObject);
var
  Indices: TIntegerDynArray;
begin
  Indices := CollectAllQueryRowIndices;
  if Length(Indices) > 0 then
    Clipboard.AsText := BuildMarkdownForRows(Indices);
end;

procedure TQueryResultGridFrame.miCopyAsInClauseClick(Sender: TObject);
var
  Sel: TGridRect;
  MinR, MaxR, MinC, MaxC, R, C, DataIdx, I: Integer;
  Row: TQueryRow;
  ValSql, Joined: string;
  Values, Seen: TStringList;
begin
  if (FResult = nil) or (not FResult.HasResultSet) or (VisibleDataRowCount = 0) then
    Exit;

  Sel := grdResults.Selection;
  MinR := Max(1, Min(Sel.Top, Sel.Bottom));
  MaxR := Min(VisibleDataRowCount, Max(Sel.Top, Sel.Bottom));
  MinC := Max(0, Min(Sel.Left, Sel.Right));
  MaxC := Min(FResult.ColumnCount - 1, Max(Sel.Left, Sel.Right));
  if (MinR > MaxR) or (MinC > MaxC) then
    Exit;

  Values := TStringList.Create;
  Seen := TStringList.Create;
  try
    Seen.CaseSensitive := False;
    Seen.Sorted := True;
    for R := MinR to MaxR do
    begin
      DataIdx := DataRowIndexForGridRow(R);
      if (DataIdx < 0) or (DataIdx >= FResult.RowCount) then
        Continue;
      Row := FResult.GetRow(DataIdx);
      for C := MinC to MaxC do
      begin
        if (C < Length(Row)) and (not Row[C].IsNull) then
        begin
          ValSql := FormatCellSqlValue(C, Row);
          if Seen.IndexOf(ValSql) < 0 then
          begin
            Seen.Add(ValSql);
            Values.Add(ValSql);
          end;
        end;
      end;
    end;

    if Values.Count = 0 then
      Exit;

    Joined := '';
    for I := 0 to Values.Count - 1 do
    begin
      if I > 0 then
        Joined := Joined + ', ';
      Joined := Joined + Values[I];
    end;
    Clipboard.AsText := 'IN (' + Joined + ')';
  finally
    Seen.Free;
    Values.Free;
  end;
end;

procedure TQueryResultGridFrame.miCopySelectedInsertClick(Sender: TObject);
var
  Sel: TGridRect;
  Indices: TIntegerDynArray;
begin
  if (FResult = nil) or (not FResult.HasResultSet) or (VisibleDataRowCount = 0) then
    Exit;

  Sel := grdResults.Selection;
  if Sel.Top = Sel.Bottom then
    Indices := CollectSingleRecordIndex
  else
    Indices := CollectTargetDataRowIndices(False);

  if Length(Indices) > 0 then
    Clipboard.AsText := BuildInsertSqlForRows(Indices);
end;

function TryParseGridFloat(const AStr: string; out AVal: Double): Boolean;
var
  S, NormStr: string;
  DotPos, CommaPos: Integer;
  InvFmt: TFormatSettings;
begin
  S := Trim(AStr);
  if S = '' then
    Exit(False);
  InvFmt := DefaultFormatSettings;
  InvFmt.DecimalSeparator := '.';
  DotPos := Pos('.', S);
  CommaPos := Pos(',', S);
  if (CommaPos > 0) and (DotPos = 0) then
    NormStr := StringReplace(S, ',', '.', [rfReplaceAll])
  else if (CommaPos > 0) and (DotPos > 0) then
  begin
    if CommaPos > DotPos then
      NormStr := StringReplace(StringReplace(S, '.', '', [rfReplaceAll]), ',', '.', [rfReplaceAll])
    else
      NormStr := StringReplace(S, ',', '', [rfReplaceAll]);
  end
  else
    NormStr := S;
  Result := TryStrToFloat(NormStr, AVal, InvFmt);
end;

procedure TQueryResultGridFrame.SetShowSummaryFooter(const AVisible: Boolean);
begin
  FShowSummaryFooter := AVisible;
  if (pnlSummaryFooter <> nil) and (pnlGridFooter <> nil) then
  begin
    pnlSummaryFooter.Visible := FShowSummaryFooter;
    if FShowSummaryFooter then
      pnlSummaryFooter.Top := pnlGridFooter.Top - 1;
  end;
  if btnToggleSummaryFooter <> nil then
  begin
    if FShowSummaryFooter then
    begin
      btnToggleSummaryFooter.Caption := 'Σ Totais ✓';
      btnToggleSummaryFooter.Font.Style := [fsBold];
    end
    else
    begin
      btnToggleSummaryFooter.Caption := 'Σ Totais';
      btnToggleSummaryFooter.Font.Style := [];
    end;
  end;
  if miToggleSummaryFooter <> nil then
    miToggleSummaryFooter.Checked := FShowSummaryFooter;
  if FShowSummaryFooter then
    RecalculateSummaryFooter;
end;

procedure TQueryResultGridFrame.btnToggleSummaryFooterClick(Sender: TObject);
begin
  SetShowSummaryFooter(not FShowSummaryFooter);
end;

procedure TQueryResultGridFrame.grdResultsHeaderSized(Sender: TObject; IsColumn: Boolean; Index: Integer);
begin
  if FShowSummaryFooter and (pbSummaryFooter <> nil) then
    pbSummaryFooter.Invalidate;
end;

procedure TQueryResultGridFrame.grdResultsResize(Sender: TObject);
begin
  if FShowSummaryFooter and (pbSummaryFooter <> nil) then
    pbSummaryFooter.Invalidate;
end;

procedure TQueryResultGridFrame.ComputeColumnAggregate(
  const AColIndex: Integer;
  const AKind: TGridFooterAggKind;
  out ADisplayText, ARawText: string
);
var
  R, DataIdx, VisCount, NonNullCount, NumCount: Integer;
  Row: TQueryRow;
  ValStr, MinText, MaxText: string;
  CurNum, SumVal, MinNum, MaxNum: Double;
  AllNumeric: Boolean;
begin
  ADisplayText := '';
  ARawText := '';
  if (AKind = gfaNone) or (FResult = nil) or (not FResult.HasResultSet) or
     (AColIndex < 0) or (AColIndex >= FResult.ColumnCount) then
    Exit;

  VisCount := VisibleDataRowCount;
  NonNullCount := 0;
  NumCount := 0;
  SumVal := 0;
  MinNum := 0;
  MaxNum := 0;
  MinText := '';
  MaxText := '';
  AllNumeric := True;

  for R := 0 to VisCount - 1 do
  begin
    if FFilterActive then
      DataIdx := FFilteredRowIndices[R]
    else
      DataIdx := R;
    if (DataIdx < 0) or (DataIdx >= FResult.RowCount) then
      Continue;
    Row := FResult.GetRow(DataIdx);
    if (AColIndex >= Length(Row)) or Row[AColIndex].IsNull then
      Continue;

    Inc(NonNullCount);
    ValStr := Row[AColIndex].AsText;

    if TryParseGridFloat(ValStr, CurNum) then
    begin
      if NumCount = 0 then
      begin
        MinNum := CurNum;
        MaxNum := CurNum;
      end
      else
      begin
        if CurNum < MinNum then
          MinNum := CurNum;
        if CurNum > MaxNum then
          MaxNum := CurNum;
      end;
      SumVal := SumVal + CurNum;
      Inc(NumCount);
    end
    else
      AllNumeric := False;

    if NonNullCount = 1 then
    begin
      MinText := ValStr;
      MaxText := ValStr;
    end
    else
    begin
      if CompareText(ValStr, MinText) < 0 then
        MinText := ValStr;
      if CompareText(ValStr, MaxText) > 0 then
        MaxText := ValStr;
    end;
  end;

  case AKind of
    gfaCount:
      begin
        ARawText := IntToStr(NonNullCount);
        ADisplayText := 'Cnt: ' + ARawText;
      end;
    gfaSum:
      if NumCount > 0 then
      begin
        ARawText := FormatFloat('#,##0.####', SumVal);
        ADisplayText := 'Σ ' + ARawText;
      end
      else
        ADisplayText := 'Σ -';
    gfaAvg:
      if NumCount > 0 then
      begin
        ARawText := FormatFloat('#,##0.####', SumVal / NumCount);
        ADisplayText := 'Ø ' + ARawText;
      end
      else
        ADisplayText := 'Ø -';
    gfaMin:
      if NonNullCount = 0 then
        ADisplayText := 'Mín: -'
      else if AllNumeric and (NumCount > 0) then
      begin
        ARawText := FormatFloat('#,##0.####', MinNum);
        ADisplayText := 'Mín: ' + ARawText;
      end
      else
      begin
        ARawText := MinText;
        ADisplayText := 'Mín: ' + MinText;
      end;
    gfaMax:
      if NonNullCount = 0 then
        ADisplayText := 'Máx: -'
      else if AllNumeric and (NumCount > 0) then
      begin
        ARawText := FormatFloat('#,##0.####', MaxNum);
        ADisplayText := 'Máx: ' + ARawText;
      end
      else
      begin
        ARawText := MaxText;
        ADisplayText := 'Máx: ' + MaxText;
      end;
  end;
end;

procedure TQueryResultGridFrame.RecalculateSummaryFooter;
var
  ColCnt, OldLen, C: Integer;
begin
  if (FResult = nil) or (not FResult.HasResultSet) or (FResult.ColumnCount = 0) then
  begin
    SetLength(FColAggKinds, 0);
    SetLength(FColAggTexts, 0);
    SetLength(FColAggRawValues, 0);
    if pbSummaryFooter <> nil then
      pbSummaryFooter.Invalidate;
    Exit;
  end;

  ColCnt := FResult.ColumnCount;
  OldLen := Length(FColAggKinds);
  if OldLen <> ColCnt then
  begin
    SetLength(FColAggKinds, ColCnt);
    for C := OldLen to ColCnt - 1 do
      FColAggKinds[C] := gfaNone;
  end;
  SetLength(FColAggTexts, ColCnt);
  SetLength(FColAggRawValues, ColCnt);

  if FShowSummaryFooter then
  begin
    for C := 0 to ColCnt - 1 do
    begin
      if not IsColumnAggregatable(C) then
        FColAggKinds[C] := gfaNone;
      if FColAggKinds[C] <> gfaNone then
        ComputeColumnAggregate(C, FColAggKinds[C], FColAggTexts[C], FColAggRawValues[C])
      else
      begin
        FColAggTexts[C] := '';
        FColAggRawValues[C] := '';
      end;
    end;
  end
  else
  begin
    for C := 0 to ColCnt - 1 do
    begin
      if not IsColumnAggregatable(C) then
        FColAggKinds[C] := gfaNone;
    end;
  end;

  if pbSummaryFooter <> nil then
    pbSummaryFooter.Invalidate;
end;

function TQueryResultGridFrame.IsColumnAggregatable(const AColIndex: Integer): Boolean;
var
  T: string;
begin
  Result := False;
  if (FResult = nil) or (not FResult.HasResultSet) or
     (AColIndex < 0) or (AColIndex >= FResult.ColumnCount) then
    Exit;

  T := UpperCase(Trim(FResult.GetColumn(AColIndex).DataTypeName));
  Result :=
    (Pos('INT', T) > 0) or
    (Pos('FLOAT', T) > 0) or
    (Pos('DOUBLE', T) > 0) or
    (Pos('SINGLE', T) > 0) or
    (Pos('EXTENDED', T) > 0) or
    (Pos('REAL', T) > 0) or
    (Pos('DEC', T) > 0) or
    (Pos('NUM', T) > 0) or
    (Pos('BCD', T) > 0) or
    (Pos('CURR', T) > 0) or
    (Pos('MONEY', T) > 0) or
    (Pos('WORD', T) > 0) or
    (T = 'BYTE') or
    (T = 'AUTOINC');
end;

function TQueryResultGridFrame.FooterColAtX(const AX: Integer): Integer;
var
  C: Integer;
  CellR: TRect;
begin
  Result := -1;
  if (grdResults = nil) or (FResult = nil) or (not FResult.HasResultSet) then
    Exit;
  for C := grdResults.LeftCol to grdResults.ColCount - 1 do
  begin
    CellR := grdResults.CellRect(C, 0);
    if (CellR.Right > CellR.Left) and (AX >= CellR.Left) and (AX <= CellR.Right) then
      Exit(C);
  end;
end;

procedure TQueryResultGridFrame.pbSummaryFooterPaint(Sender: TObject);
var
  C, TextW, TextX, TextY: Integer;
  CellR, DrawR: TRect;
  Txt: string;
begin
  if pbSummaryFooter = nil then
    Exit;

  with pbSummaryFooter.Canvas do
  begin
    Brush.Style := bsSolid;
    Brush.Color := $00EDF2F7;
    FillRect(pbSummaryFooter.ClientRect);

    Pen.Color := $0094A3B8;
    MoveTo(0, 0);
    LineTo(pbSummaryFooter.Width, 0);

    if (grdResults = nil) or (FResult = nil) or (not FResult.HasResultSet) or
       (grdResults.ColCount <= 0) then
      Exit;

    for C := grdResults.LeftCol to grdResults.ColCount - 1 do
    begin
      CellR := grdResults.CellRect(C, 0);
      if CellR.Right <= CellR.Left then
        Continue;
      if CellR.Left > pbSummaryFooter.Width then
        Break;

      DrawR := Rect(CellR.Left, 1, CellR.Right, pbSummaryFooter.Height);
      if not IsColumnAggregatable(C) then
        Txt := ''
      else if (C < Length(FColAggKinds)) and (FColAggKinds[C] <> gfaNone) then
      begin
        Brush.Style := bsSolid;
        Brush.Color := $00E6F4EA;
        FillRect(DrawR);
        Txt := FColAggTexts[C];
        Font.Style := [fsBold];
        Font.Color := $0014532D;
      end
      else
      begin
        Txt := 'Σ ▾';
        Font.Style := [];
        Font.Color := $0094A3B8;
      end;

      Pen.Color := $00CBD5E1;
      MoveTo(CellR.Right, 1);
      LineTo(CellR.Right, pbSummaryFooter.Height);

      if Txt <> '' then
      begin
        Brush.Style := bsClear;
        TextW := TextWidth(Txt);
        TextY := 1 + (pbSummaryFooter.Height - 1 - TextHeight(Txt)) div 2;
        if TextW + 8 <= (DrawR.Right - DrawR.Left) then
          TextX := DrawR.Right - TextW - 5
        else
          TextX := DrawR.Left + 4;
        TextRect(DrawR, TextX, TextY, Txt);
      end;
    end;
  end;
end;

procedure TQueryResultGridFrame.pbSummaryFooterMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  Col: Integer;
  Kind: TGridFooterAggKind;
begin
  if not (Button in [mbLeft, mbRight]) then
    Exit;
  Col := FooterColAtX(X);
  if (Col < 0) or (Col >= Length(FColAggKinds)) or (pmFooterAgg = nil) or
     (not IsColumnAggregatable(Col)) then
    Exit;

  FFooterClickedCol := Col;
  Kind := FColAggKinds[Col];
  miAggSum.Checked := (Kind = gfaSum);
  miAggAvg.Checked := (Kind = gfaAvg);
  miAggMin.Checked := (Kind = gfaMin);
  miAggMax.Checked := (Kind = gfaMax);
  miAggCount.Checked := (Kind = gfaCount);
  miAggNone.Checked := (Kind = gfaNone);
  miAggCopyValue.Enabled := (Col < Length(FColAggRawValues)) and (FColAggRawValues[Col] <> '');
  pmFooterAgg.PopUp(Mouse.CursorPos.X, Mouse.CursorPos.Y);
end;

procedure TQueryResultGridFrame.miAggKindClick(Sender: TObject);
begin
  if (not (Sender is TMenuItem)) or (FFooterClickedCol < 0) or
     (FFooterClickedCol >= Length(FColAggKinds)) or
     (not IsColumnAggregatable(FFooterClickedCol)) then
    Exit;
  FColAggKinds[FFooterClickedCol] := TGridFooterAggKind(TMenuItem(Sender).Tag);
  RecalculateSummaryFooter;
end;

procedure TQueryResultGridFrame.miAggClearAllClick(Sender: TObject);
var
  C: Integer;
begin
  for C := 0 to High(FColAggKinds) do
    FColAggKinds[C] := gfaNone;
  RecalculateSummaryFooter;
end;

procedure TQueryResultGridFrame.miAggCopyValueClick(Sender: TObject);
begin
  if (FFooterClickedCol >= 0) and (FFooterClickedCol < Length(FColAggRawValues)) and
     (FColAggRawValues[FFooterClickedCol] <> '') then
    Clipboard.AsText := FColAggRawValues[FFooterClickedCol];
end;

function TQueryResultGridFrame.FindMatchingColumnIndex(
  const ASearchText: string;
  const ADirection: Integer;
  const AFromCol: Integer
): Integer;
var
  Needle, ColLower: string;
  I, C, ColCount, StartCol, Step, PrefixMatch, SubMatch: Integer;
begin
  Result := -1;
  Needle := LowerCase(Trim(ASearchText));
  if (Needle = '') or (FResult = nil) or (not FResult.HasResultSet) or (FResult.ColumnCount = 0) then
    Exit;

  ColCount := FResult.ColumnCount;
  if ADirection = 0 then
  begin
    PrefixMatch := -1;
    SubMatch := -1;
    for C := 0 to ColCount - 1 do
    begin
      ColLower := LowerCase(FResult.GetColumn(C).Name);
      if ColLower = Needle then
        Exit(C);
      if (PrefixMatch < 0) and (Copy(ColLower, 1, Length(Needle)) = Needle) then
        PrefixMatch := C
      else if (SubMatch < 0) and (Pos(Needle, ColLower) > 0) then
        SubMatch := C;
    end;
    if PrefixMatch >= 0 then
      Result := PrefixMatch
    else
      Result := SubMatch;
    Exit;
  end;

  Step := IfThen(ADirection > 0, 1, -1);
  if (AFromCol >= 0) and (AFromCol < ColCount) then
    StartCol := AFromCol
  else
    StartCol := IfThen(Step > 0, -1, 0);

  for I := 1 to ColCount do
  begin
    C := ((StartCol + I * Step) mod ColCount + ColCount) mod ColCount;
    ColLower := LowerCase(FResult.GetColumn(C).Name);
    if Pos(Needle, ColLower) > 0 then
      Exit(C);
  end;
end;

procedure TQueryResultGridFrame.FocusColumnByIndex(const AColIndex: Integer; const AFocusGrid: Boolean);
var
  ColRect: TRect;
begin
  if (FResult = nil) or (not FResult.HasResultSet) or
     (AColIndex < 0) or (AColIndex >= FResult.ColumnCount) or
     (AColIndex >= grdResults.ColCount) then
    Exit;

  if grdResults.EditorMode then
    grdResults.EditorMode := False;
  if FHasPendingEdit then
    CommitPendingCellEdit;

  if (grdResults.RowCount > 1) and (grdResults.Row < 1) then
    grdResults.Row := 1;

  FMatchedColumnIndex := AColIndex;
  grdResults.Col := AColIndex;

  ColRect := grdResults.CellRect(AColIndex, 0);
  if (ColRect.Right <= ColRect.Left) or
     (ColRect.Left < 0) or
     (ColRect.Right > grdResults.ClientWidth) then
    grdResults.LeftCol := Max(grdResults.FixedCols, AColIndex);

  grdResults.Invalidate;
  if FShowSummaryFooter and (pbSummaryFooter <> nil) then
    pbSummaryFooter.Invalidate;
  UpdateEditButtonsState;
  UpdateSidePanelContent;
  UpdateSummaryText;

  if AFocusGrid and grdResults.CanFocus then
    grdResults.SetFocus;
end;

procedure TQueryResultGridFrame.edtFindColumnChange(Sender: TObject);
var
  MatchCol: Integer;
begin
  if FUpdatingFindColUI or (edtFindColumn = nil) then
    Exit;

  if Trim(edtFindColumn.Text) = '' then
  begin
    FMatchedColumnIndex := -1;
    edtFindColumn.Color := clWindow;
    grdResults.Invalidate;
    Exit;
  end;

  MatchCol := FindMatchingColumnIndex(edtFindColumn.Text, 0, grdResults.Col);
  if MatchCol >= 0 then
  begin
    edtFindColumn.Color := clWindow;
    FocusColumnByIndex(MatchCol, False);
  end
  else
  begin
    FMatchedColumnIndex := -1;
    edtFindColumn.Color := TColor($00E6E6FF);
    grdResults.Invalidate;
  end;
end;

procedure TQueryResultGridFrame.edtFindColumnKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  MatchCol, StartCol: Integer;
begin
  if edtFindColumn = nil then
    Exit;

  if Key = VK_RETURN then
  begin
    Key := 0;
    MatchCol := FMatchedColumnIndex;
    if MatchCol < 0 then
      MatchCol := FindMatchingColumnIndex(edtFindColumn.Text, 0, grdResults.Col);
    if MatchCol >= 0 then
      FocusColumnByIndex(MatchCol, True)
    else if grdResults.CanFocus then
      grdResults.SetFocus;
  end
  else if Key = VK_ESCAPE then
  begin
    Key := 0;
    FUpdatingFindColUI := True;
    try
      edtFindColumn.Text := '';
      edtFindColumn.Color := clWindow;
    finally
      FUpdatingFindColUI := False;
    end;
    FMatchedColumnIndex := -1;
    grdResults.Invalidate;
    if grdResults.CanFocus then
      grdResults.SetFocus;
  end
  else if (Key = VK_DOWN) or ((Key = VK_F3) and not (ssShift in Shift)) then
  begin
    Key := 0;
    StartCol := IfThen(FMatchedColumnIndex >= 0, FMatchedColumnIndex, grdResults.Col);
    MatchCol := FindMatchingColumnIndex(edtFindColumn.Text, 1, StartCol);
    if MatchCol >= 0 then
    begin
      edtFindColumn.Color := clWindow;
      FocusColumnByIndex(MatchCol, False);
    end;
  end
  else if (Key = VK_UP) or ((Key = VK_F3) and (ssShift in Shift)) then
  begin
    Key := 0;
    StartCol := IfThen(FMatchedColumnIndex >= 0, FMatchedColumnIndex, grdResults.Col);
    MatchCol := FindMatchingColumnIndex(edtFindColumn.Text, -1, StartCol);
    if MatchCol >= 0 then
    begin
      edtFindColumn.Color := clWindow;
      FocusColumnByIndex(MatchCol, False);
    end;
  end;
end;

procedure TQueryResultGridFrame.edtFindColumnKeyPress(Sender: TObject; var Key: Char);
begin
  if Key in [#13, #27] then
    Key := #0;
end;

procedure TQueryResultGridFrame.miFindColumnClick(Sender: TObject);
begin
  if (edtFindColumn <> nil) and edtFindColumn.Enabled and edtFindColumn.CanFocus then
  begin
    edtFindColumn.SetFocus;
    edtFindColumn.SelectAll;
  end;
end;

function TQueryResultGridFrame.GetColumnTemporalKind(const AColIndex: Integer): TGridTemporalKind;
var
  T: string;
begin
  Result := gtkNone;
  if (FResult = nil) or (not FResult.HasResultSet) or
     (AColIndex < 0) or (AColIndex >= FResult.ColumnCount) then
    Exit;

  T := UpperCase(Trim(FResult.GetColumn(AColIndex).DataTypeName));
  if (Pos('TIMESTAMP', T) > 0) or (Pos('DATETIME', T) > 0) then
    Result := gtkTimeStamp
  else if Pos('DATE', T) > 0 then
    Result := gtkDate;
end;

function TQueryResultGridFrame.TryParseTemporalCellText(const AText: string; out ADateTime: TDateTime): Boolean;
var
  S, DatePart, TimePart: string;
  SpacePos: Integer;
  Y, M, D, H, N, Sec: Word;
  TimeVal: TDateTime;
  FS: TFormatSettings;

  function TryParseYmd(const ADateStr: string; out AY, AM, AD: Word): Boolean;
  var
    P1, P2: Integer;
  begin
    Result := False;
    if (Length(ADateStr) >= 10) and (ADateStr[5] = '-') and (ADateStr[8] = '-') then
    begin
      AY := StrToIntDef(Copy(ADateStr, 1, 4), 0);
      AM := StrToIntDef(Copy(ADateStr, 6, 2), 0);
      AD := StrToIntDef(Copy(ADateStr, 9, 2), 0);
      Result := (AY >= 1) and (AM >= 1) and (AM <= 12) and (AD >= 1) and (AD <= 31);
      Exit;
    end;
    P1 := Pos('/', ADateStr);
    P2 := Pos('/', Copy(ADateStr, P1 + 1, MaxInt));
    if (P1 >= 2) and (P2 >= 2) then
    begin
      AD := StrToIntDef(Copy(ADateStr, 1, P1 - 1), 0);
      AM := StrToIntDef(Copy(ADateStr, P1 + 1, P2 - 1), 0);
      AY := StrToIntDef(Copy(ADateStr, P1 + P2 + 1, 4), 0);
      Result := (AY >= 1) and (AM >= 1) and (AM <= 12) and (AD >= 1) and (AD <= 31);
    end;
  end;

begin
  Result := False;
  ADateTime := Now;
  S := Trim(AText);
  if S = '' then
    Exit;

  SpacePos := Pos(' ', S);
  if SpacePos = 0 then
    SpacePos := Pos('T', S);
  if SpacePos > 0 then
  begin
    DatePart := Copy(S, 1, SpacePos - 1);
    TimePart := Trim(Copy(S, SpacePos + 1, MaxInt));
  end
  else
  begin
    DatePart := S;
    TimePart := '';
  end;

  if TryParseYmd(DatePart, Y, M, D) then
  begin
    try
      ADateTime := EncodeDate(Y, M, D);
      if TimePart <> '' then
      begin
        H := StrToIntDef(Copy(TimePart, 1, 2), 0);
        N := StrToIntDef(Copy(TimePart, 4, 2), 0);
        Sec := StrToIntDef(Copy(TimePart, 7, 2), 0);
        if (H <= 23) and (N <= 59) and (Sec <= 59) then
          ADateTime := ADateTime + EncodeTime(H, N, Sec, 0)
        else if TryStrToTime(TimePart, TimeVal) then
          ADateTime := ADateTime + Frac(TimeVal);
      end;
      Exit(True);
    except
    end;
  end;

  FS := DefaultFormatSettings;
  if TryStrToDateTime(S, ADateTime, FS) or TryStrToDate(S, ADateTime, FS) then
    Exit(True);
end;

procedure TQueryResultGridFrame.OpenDateTimePickerForCurrentCell;
var
  RowIdx, ColIdx: Integer;
  Kind: TGridTemporalKind;
  OldRow: TQueryRow;
  InitialDT, ChosenDT: TDateTime;
  FormattedVal, Err: string;
  Dlg: TForm;
  Cal: TCalendar;
  PnlTime, PnlBtns: TPanel;
  LblTime, LblColon1, LblColon2: TLabel;
  SpnHour, SpnMin, SpnSec: TSpinEdit;
  BtnToday, BtnNull, BtnCancel, BtnOk: TButton;
  DlgRes: TModalResult;
begin
  RowIdx := DataRowIndexForGridRow(grdResults.Row);
  ColIdx := grdResults.Col;
  if (not FEditable) or (FResult = nil) or (RowIdx < 0) or (RowIdx >= FResult.RowCount) or
     (ColIdx < 0) or (ColIdx >= FResult.ColumnCount) then
    Exit;

  Kind := GetColumnTemporalKind(ColIdx);
  if Kind = gtkNone then
    Exit;

  if grdResults.EditorMode then
    grdResults.EditorMode := False;
  if GetCaptureControl = grdResults then
    SetCaptureControl(nil);
  FHasPendingEdit := False;

  OldRow := FResult.GetRow(RowIdx);
  InitialDT := Now;
  if (ColIdx < Length(OldRow)) and (not OldRow[ColIdx].IsNull) then
  begin
    if not TryParseTemporalCellText(OldRow[ColIdx].AsText, InitialDT) then
      InitialDT := Now;
  end;

  Dlg := TForm.CreateNew(Self);
  try
    if Kind = gtkTimeStamp then
      Dlg.Caption := Format('Selecionar Data e Hora — %s', [FResult.GetColumn(ColIdx).Name])
    else
      Dlg.Caption := Format('Selecionar Data — %s', [FResult.GetColumn(ColIdx).Name]);
    Dlg.BorderStyle := bsDialog;
    Dlg.Position := poMainFormCenter;
    Dlg.Width := 340;
    if Kind = gtkTimeStamp then
      Dlg.Height := 335
    else
      Dlg.Height := 290;

    Cal := TCalendar.Create(Dlg);
    Cal.Parent := Dlg;
    Cal.Align := alClient;
    Cal.BorderSpacing.Around := 8;
    Cal.DateTime := DateOf(InitialDT);

    SpnHour := nil;
    SpnMin := nil;
    SpnSec := nil;
    if Kind = gtkTimeStamp then
    begin
      PnlTime := TPanel.Create(Dlg);
      PnlTime.Parent := Dlg;
      PnlTime.Align := alBottom;
      PnlTime.Height := 38;
      PnlTime.BevelOuter := bvNone;

      LblTime := TLabel.Create(PnlTime);
      LblTime.Parent := PnlTime;
      LblTime.Left := 12;
      LblTime.Top := 10;
      LblTime.Caption := 'Hora:';

      SpnHour := TSpinEdit.Create(PnlTime);
      SpnHour.Parent := PnlTime;
      SpnHour.Left := 52;
      SpnHour.Top := 6;
      SpnHour.Width := 54;
      SpnHour.MinValue := 0;
      SpnHour.MaxValue := 23;
      SpnHour.Value := HourOf(InitialDT);

      LblColon1 := TLabel.Create(PnlTime);
      LblColon1.Parent := PnlTime;
      LblColon1.Left := 110;
      LblColon1.Top := 10;
      LblColon1.Caption := ':';

      SpnMin := TSpinEdit.Create(PnlTime);
      SpnMin.Parent := PnlTime;
      SpnMin.Left := 118;
      SpnMin.Top := 6;
      SpnMin.Width := 54;
      SpnMin.MinValue := 0;
      SpnMin.MaxValue := 59;
      SpnMin.Value := MinuteOf(InitialDT);

      LblColon2 := TLabel.Create(PnlTime);
      LblColon2.Parent := PnlTime;
      LblColon2.Left := 176;
      LblColon2.Top := 10;
      LblColon2.Caption := ':';

      SpnSec := TSpinEdit.Create(PnlTime);
      SpnSec.Parent := PnlTime;
      SpnSec.Left := 184;
      SpnSec.Top := 6;
      SpnSec.Width := 54;
      SpnSec.MinValue := 0;
      SpnSec.MaxValue := 59;
      SpnSec.Value := SecondOf(InitialDT);
    end;

    PnlBtns := TPanel.Create(Dlg);
    PnlBtns.Parent := Dlg;
    PnlBtns.Align := alBottom;
    PnlBtns.Height := 40;
    PnlBtns.BevelOuter := bvNone;

    BtnToday := TButton.Create(PnlBtns);
    BtnToday.Parent := PnlBtns;
    BtnToday.Left := 8;
    BtnToday.Top := 7;
    BtnToday.Width := 64;
    BtnToday.Height := 26;
    if Kind = gtkTimeStamp then
      BtnToday.Caption := 'Agora'
    else
      BtnToday.Caption := 'Hoje';
    BtnToday.ModalResult := mrYes;

    BtnNull := TButton.Create(PnlBtns);
    BtnNull.Parent := PnlBtns;
    BtnNull.Left := 76;
    BtnNull.Top := 7;
    BtnNull.Width := 82;
    BtnNull.Height := 26;
    BtnNull.Caption := 'Definir NULL';
    BtnNull.ModalResult := mrNo;

    BtnCancel := TButton.Create(PnlBtns);
    BtnCancel.Parent := PnlBtns;
    BtnCancel.Left := 166;
    BtnCancel.Top := 7;
    BtnCancel.Width := 78;
    BtnCancel.Height := 26;
    BtnCancel.Caption := 'Cancelar';
    BtnCancel.Cancel := True;
    BtnCancel.ModalResult := mrCancel;

    BtnOk := TButton.Create(PnlBtns);
    BtnOk.Parent := PnlBtns;
    BtnOk.Left := 248;
    BtnOk.Top := 7;
    BtnOk.Width := 78;
    BtnOk.Height := 26;
    BtnOk.Caption := 'OK';
    BtnOk.Default := True;
    BtnOk.ModalResult := mrOk;

    ApplyModernTheme(Dlg);
    DlgRes := Dlg.ShowModal;

    if DlgRes = mrNo then
    begin
      btnSetNullClick(nil);
      Exit;
    end;

    if not (DlgRes in [mrOk, mrYes]) then
      Exit;

    if DlgRes = mrYes then
      ChosenDT := Now
    else if Kind = gtkTimeStamp then
      ChosenDT := DateOf(Cal.DateTime) + EncodeTime(SpnHour.Value, SpnMin.Value, SpnSec.Value, 0)
    else
      ChosenDT := DateOf(Cal.DateTime);

    if Kind = gtkTimeStamp then
      FormattedVal := FormatDateTime('yyyy-mm-dd hh:nn:ss', ChosenDT)
    else
      FormattedVal := FormatDateTime('yyyy-mm-dd', ChosenDT);

    if RowIdx = FNewRowIndex then
    begin
      FResult.UpdateCell(RowIdx, ColIdx, False, FormattedVal);
      grdResults.Invalidate;
      RecalculateSummaryFooter;
      UpdateSidePanelContent;
      Exit;
    end;

    if Assigned(FOnUpdateCell) then
    begin
      if FOnUpdateCell(RowIdx, ColIdx, OldRow, False, FormattedVal, Err) then
      begin
        FResult.UpdateCell(RowIdx, ColIdx, False, FormattedVal);
        grdResults.Invalidate;
        RecalculateSummaryFooter;
        UpdateSidePanelContent;
      end
      else
        MessageDlg('Erro ao Atualizar Célula', Err, mtError, [mbOK], 0);
    end;
  finally
    Dlg.Free;
  end;
end;

procedure TQueryResultGridFrame.HandleDeferredOpenDateTimePicker(Data: PtrInt);
begin
  if (csDestroying in ComponentState) or (not FEditable) then
    Exit;
  OpenDateTimePickerForCurrentCell;
end;

procedure TQueryResultGridFrame.grdResultsMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  ACol, ARow: Integer;
  CellR: TRect;
begin
  if (Button <> mbLeft) or (not FPendingDatePickerClick) then
    Exit;

  FPendingDatePickerClick := False;
  if (not FEditable) or (FResult = nil) or (not FResult.HasResultSet) then
    Exit;

  grdResults.MouseToCell(X, Y, ACol, ARow);
  if (ACol = FPendingDatePickerCol) and (ARow = FPendingDatePickerRow) and
     (ACol = grdResults.Col) and (ARow = grdResults.Row) and
     (DataRowIndexForGridRow(ARow) >= 0) and
     (GetColumnTemporalKind(ACol) <> gtkNone) then
  begin
    CellR := grdResults.CellRect(ACol, ARow);
    if ((CellR.Right - CellR.Left) >= 44) and
       (X >= CellR.Right - 20) and (X <= CellR.Right) and
       (Forms.Application <> nil) then
      Forms.Application.QueueAsyncCall(@HandleDeferredOpenDateTimePicker, 0);
  end;
end;

procedure TQueryResultGridFrame.miEditDateTimeClick(Sender: TObject);
begin
  OpenDateTimePickerForCurrentCell;
end;

end.
