unit Presentation.NewTableForm;

{$mode objfpc}{$H+}

interface

uses
  Classes,
  SysUtils,
  Types,
  Clipbrd,
  Forms,
  Controls,
  Graphics,
  Dialogs,
  StdCtrls,
  ExtCtrls,
  ComCtrls,
  Grids,
  Spin,
  LCLType,
  SynEdit,
  SynHighlighterSQL,
  Domain.DatabaseTypes,
  Domain.ConnectionProfile,
  Domain.Interfaces,
  Domain.TableStructureTypes,
  Domain.TableDdlBuilder,
  Application.ManageTableStructureUseCase;

type
  TOnNewTableOpenSqlScript = procedure(
    const AProfile: TConnectionProfile;
    const ATitle, ASqlText: string
  ) of object;

  TNewTableColumnDraft = record
    ColumnName: string;
    DataType: string;
    NotNull: Boolean;
    IsPrimaryKey: Boolean;
    DefaultValue: string;
    Description: string;
  end;

  { Tela estilo IBExpert para criação de nova tabela (Firebird, PostgreSQL e MariaDB) }
  TNewTableForm = class(TForm)
  private
    FProfile: TConnectionProfile;
    FUseCase: TManageTableStructureUseCase;
    FOnOpenSqlScript: TOnNewTableOpenSqlScript;
    FColumns: array of TNewTableColumnDraft;
    FUpdatingUI: Boolean;
    FPkNameManuallyEdited: Boolean;
    FGenNameManuallyEdited: Boolean;
    FTrigNameManuallyEdited: Boolean;
    FFuncNameManuallyEdited: Boolean;
    FCreatedTableName: string;
    FCreatedGenerator: Boolean;
    FCreatedTrigger: Boolean;

    { Controles Top }
    pnlTop: TPanel;
    lblConnInfo: TLabel;
    lblTableName: TLabel;
    edtTableName: TEdit;
    lblPkName: TLabel;
    edtPkName: TEdit;

    { Controles Campos }
    pnlFieldsSection: TPanel;
    pnlFieldsBar: TFlowPanel;
    btnAddIdPk: TButton;
    btnAddField: TButton;
    btnEditField: TButton;
    btnRemoveField: TButton;
    btnMoveUp: TButton;
    btnMoveDown: TButton;
    grdFields: TStringGrid;

    splCenter: TSplitter;

    { Controles Inferiores (AutoInc / Prévia DDL) }
    pgBottom: TPageControl;
    tsAutoInc: TTabSheet;
    pnlAutoIncContent: TPanel;
    lblPkCol: TLabel;
    cbPkColumn: TComboBox;
    chkUseAutoIncrement: TCheckBox;
    gbGenerator: TGroupBox;
    chkCreateGenerator: TCheckBox;
    lblGenName: TLabel;
    edtGeneratorName: TEdit;
    lblGenInitial: TLabel;
    spnGenInitialValue: TSpinEdit;
    gbTrigger: TGroupBox;
    chkCreateTrigger: TCheckBox;
    lblTrigName: TLabel;
    edtTriggerName: TEdit;
    lblTrigFuncName: TLabel;
    edtTriggerFuncName: TEdit;
    lblAutoIncHint: TLabel;

    tsPreview: TTabSheet;
    pnlPreviewBar: TFlowPanel;
    btnCopyDDL: TButton;
    btnOpenInSql: TButton;
    SynPreview: TSynEdit;
    SynSqlSyn: TSynSQLSyn;

    { Rodapé }
    pnlFooter: TPanel;
    chkOpenAfterCreate: TCheckBox;
    btnCreate: TButton;
    btnCancel: TButton;

    procedure BuildUI;
    procedure PopulateTypePickList;
    function DefaultIdType: string;
    function DefaultStringType: string;
    function NormalizeObjName(const AName: string): string;
    procedure UpdateSuggestedNames;
    procedure RefreshFieldsGrid;
    procedure RefreshPkColumnCombo;
    procedure UpdateAutoIncControlsState;
    procedure RefreshPreviewDDL;
    function BuildStructureFromUI(
      const AStructure: TTableStructure;
      out AAutoInc: TNewTableAutoIncOptions
    ): Boolean;
    function ShowFieldModal(const AIsEdit: Boolean; var ADraft: TNewTableColumnDraft): Boolean;

    { Eventos }
    procedure edtTableNameChange(Sender: TObject);
    procedure edtPkNameChange(Sender: TObject);
    procedure edtGeneratorNameChange(Sender: TObject);
    procedure edtTriggerNameChange(Sender: TObject);
    procedure edtTriggerFuncNameChange(Sender: TObject);
    procedure chkUseAutoIncrementClick(Sender: TObject);
    procedure chkCreateGeneratorClick(Sender: TObject);
    procedure chkCreateTriggerClick(Sender: TObject);
    procedure cbPkColumnChange(Sender: TObject);
    procedure spnGenInitialValueChange(Sender: TObject);

    procedure btnAddIdPkClick(Sender: TObject);
    procedure btnAddFieldClick(Sender: TObject);
    procedure btnEditFieldClick(Sender: TObject);
    procedure btnRemoveFieldClick(Sender: TObject);
    procedure btnMoveUpClick(Sender: TObject);
    procedure btnMoveDownClick(Sender: TObject);

    procedure grdFieldsDrawCell(
      Sender: TObject;
      aCol, aRow: Integer;
      aRect: TRect;
      aState: TGridDrawState
    );
    procedure grdFieldsMouseDown(
      Sender: TObject;
      Button: TMouseButton;
      Shift: TShiftState;
      X, Y: Integer
    );
    procedure grdFieldsKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure grdFieldsSelectEditor(
      Sender: TObject;
      aCol, aRow: Integer;
      var Editor: TWinControl
    );
    procedure grdFieldsSetEditText(
      Sender: TObject;
      aCol, aRow: Integer;
      const Value: string
    );
    procedure grdFieldsDblClick(Sender: TObject);

    procedure btnCopyDDLClick(Sender: TObject);
    procedure btnOpenInSqlClick(Sender: TObject);
    procedure btnCreateClick(Sender: TObject);
  public
    class function Execute(
      const AProfile: TConnectionProfile;
      const AUseCase: TManageTableStructureUseCase;
      out ACreatedTableName: string;
      out AOpenAfterCreate: Boolean;
      out ACreatedGenerator: Boolean;
      out ACreatedTrigger: Boolean;
      const AOnOpenSqlScript: TOnNewTableOpenSqlScript = nil
    ): Boolean;
  end;

implementation

uses
  Presentation.DdlPreviewDialog;

const
  COL_IDX_NUM = 0;
  COL_IDX_NAME = 1;
  COL_IDX_TYPE = 2;
  COL_IDX_NOTNULL = 3;
  COL_IDX_PK = 4;
  COL_IDX_DEFAULT = 5;
  COL_IDX_DESC = 6;

function DbTypeLabel(const ADbType: TDatabaseType): string;
begin
  case ADbType of
    dtFirebird: Result := 'Firebird';
    dtPostgreSQL: Result := 'PostgreSQL';
    dtMariaDB: Result := 'MariaDB';
  else
    Result := 'SQL';
  end;
end;

procedure FillDataTypeItems(const ADbType: TDatabaseType; const AItems: TStrings);
const
  FbTypes: array[0..15] of string = (
    'INTEGER', 'BIGINT', 'SMALLINT', 'VARCHAR(50)', 'VARCHAR(100)', 'VARCHAR(255)',
    'CHAR(1)', 'NUMERIC(15,2)', 'DECIMAL(15,2)', 'DOUBLE PRECISION',
    'DATE', 'TIME', 'TIMESTAMP', 'BOOLEAN', 'BLOB SUB_TYPE TEXT', 'BLOB SUB_TYPE BINARY'
  );
  PgTypes: array[0..17] of string = (
    'integer', 'bigint', 'smallint', 'serial', 'bigserial',
    'varchar(50)', 'varchar(100)', 'varchar(255)', 'text', 'numeric(15,2)',
    'double precision', 'boolean', 'date', 'time', 'timestamp', 'timestamptz', 'uuid', 'jsonb'
  );
  MariaTypes: array[0..15] of string = (
    'INT', 'BIGINT', 'SMALLINT', 'TINYINT(1)', 'VARCHAR(50)', 'VARCHAR(100)',
    'VARCHAR(255)', 'CHAR(1)', 'TEXT', 'DECIMAL(15,2)', 'DOUBLE',
    'BOOLEAN', 'DATE', 'TIME', 'DATETIME', 'TIMESTAMP'
  );
var
  I: Integer;
begin
  AItems.Clear;
  case ADbType of
    dtPostgreSQL:
      for I := Low(PgTypes) to High(PgTypes) do
        AItems.Add(PgTypes[I]);
    dtMariaDB:
      for I := Low(MariaTypes) to High(MariaTypes) do
        AItems.Add(MariaTypes[I]);
  else
    for I := Low(FbTypes) to High(FbTypes) do
      AItems.Add(FbTypes[I]);
  end;
end;

{ TNewTableForm }

class function TNewTableForm.Execute(
  const AProfile: TConnectionProfile;
  const AUseCase: TManageTableStructureUseCase;
  out ACreatedTableName: string;
  out AOpenAfterCreate: Boolean;
  out ACreatedGenerator: Boolean;
  out ACreatedTrigger: Boolean;
  const AOnOpenSqlScript: TOnNewTableOpenSqlScript
): Boolean;
var
  Frm: TNewTableForm;
begin
  Result := False;
  ACreatedTableName := '';
  AOpenAfterCreate := True;
  ACreatedGenerator := False;
  ACreatedTrigger := False;

  if (AProfile = nil) or (AUseCase = nil) then
    Exit;

  Frm := TNewTableForm.CreateNew(Forms.Application);
  try
    Frm.FProfile := AProfile;
    Frm.FUseCase := AUseCase;
    Frm.FOnOpenSqlScript := AOnOpenSqlScript;
    Frm.BuildUI;
    if Frm.ShowModal = mrOk then
    begin
      Result := True;
      ACreatedTableName := Frm.FCreatedTableName;
      AOpenAfterCreate := Frm.chkOpenAfterCreate.Checked;
      ACreatedGenerator := Frm.FCreatedGenerator;
      ACreatedTrigger := Frm.FCreatedTrigger;
    end;
  finally
    Frm.Free;
  end;
end;

function TNewTableForm.DefaultIdType: string;
begin
  case FProfile.DatabaseType of
    dtPostgreSQL: Result := 'integer';
    dtMariaDB: Result := 'INT';
  else
    Result := 'INTEGER';
  end;
end;

function TNewTableForm.DefaultStringType: string;
begin
  if FProfile.DatabaseType = dtPostgreSQL then
    Result := 'varchar(100)'
  else
    Result := 'VARCHAR(100)';
end;

function TNewTableForm.NormalizeObjName(const AName: string): string;
begin
  Result := Trim(AName);
  if FProfile.DatabaseType = dtFirebird then
    Result := UpperCase(Result)
  else
    Result := LowerCase(Result);
end;

procedure TNewTableForm.BuildUI;
var
  PnlRow1: TPanel;
begin
  Caption := Format('Nova Tabela - %s (%s)', [FProfile.Name, DbTypeLabel(FProfile.DatabaseType)]);
  Width := 920;
  Height := 670;
  Constraints.MinWidth := 760;
  Constraints.MinHeight := 540;
  Position := poScreenCenter;
  BorderStyle := bsSizeable;

  FUpdatingUI := True;
  try
    { 1. Painel Superior }
    pnlTop := TPanel.Create(Self);
    pnlTop.Parent := Self;
    pnlTop.Align := alTop;
    pnlTop.Height := 84;
    pnlTop.BevelOuter := bvNone;
    pnlTop.BorderSpacing.Around := 8;

    lblConnInfo := TLabel.Create(Self);
    lblConnInfo.Parent := pnlTop;
    lblConnInfo.Left := 4;
    lblConnInfo.Top := 2;
    lblConnInfo.Font.Style := [fsBold];
    lblConnInfo.Caption := Format('Conexão: %s  |  Banco: %s', [FProfile.Name, DbTypeLabel(FProfile.DatabaseType)]);

    PnlRow1 := TPanel.Create(Self);
    PnlRow1.Parent := pnlTop;
    PnlRow1.Left := 0;
    PnlRow1.Top := 26;
    PnlRow1.Width := 880;
    PnlRow1.Height := 52;
    PnlRow1.Anchors := [akLeft, akTop, akRight];
    PnlRow1.BevelOuter := bvNone;

    lblTableName := TLabel.Create(Self);
    lblTableName.Parent := PnlRow1;
    lblTableName.Left := 4;
    lblTableName.Top := 2;
    lblTableName.Caption := 'Nome da Tabela:';

    edtTableName := TEdit.Create(Self);
    edtTableName.Parent := PnlRow1;
    edtTableName.Left := 4;
    edtTableName.Top := 20;
    edtTableName.Width := 320;
    if FProfile.DatabaseType = dtFirebird then
      edtTableName.Text := 'NOVA_TABELA'
    else
      edtTableName.Text := 'nova_tabela';
    edtTableName.OnChange := @edtTableNameChange;

    lblPkName := TLabel.Create(Self);
    lblPkName.Parent := PnlRow1;
    lblPkName.Left := 340;
    lblPkName.Top := 2;
    lblPkName.Caption := 'Nome da Constraint PK (opcional):';

    edtPkName := TEdit.Create(Self);
    edtPkName.Parent := PnlRow1;
    edtPkName.Left := 340;
    edtPkName.Top := 20;
    edtPkName.Width := 280;
    edtPkName.OnChange := @edtPkNameChange;

    { 2. Rodapé }
    pnlFooter := TPanel.Create(Self);
    pnlFooter.Parent := Self;
    pnlFooter.Align := alBottom;
    pnlFooter.Height := 46;
    pnlFooter.BevelOuter := bvNone;
    pnlFooter.BorderSpacing.Around := 8;

    chkOpenAfterCreate := TCheckBox.Create(Self);
    chkOpenAfterCreate.Parent := pnlFooter;
    chkOpenAfterCreate.Align := alLeft;
    chkOpenAfterCreate.Caption := 'Abrir tabela no editor após criar';
    chkOpenAfterCreate.Checked := True;
    chkOpenAfterCreate.BorderSpacing.Left := 4;

    btnCancel := TButton.Create(Self);
    btnCancel.Parent := pnlFooter;
    btnCancel.Align := alRight;
    btnCancel.Cancel := True;
    btnCancel.ModalResult := mrCancel;
    btnCancel.Caption := 'Cancelar';
    btnCancel.Constraints.MinWidth := 95;
    btnCancel.BorderSpacing.Left := 8;
    btnCancel.BorderSpacing.Top := 6;
    btnCancel.BorderSpacing.Bottom := 6;

    btnCreate := TButton.Create(Self);
    btnCreate.Parent := pnlFooter;
    btnCreate.Align := alRight;
    btnCreate.Default := True;
    btnCreate.Caption := 'Criar Tabela';
    btnCreate.Constraints.MinWidth := 120;
    btnCreate.BorderSpacing.Top := 6;
    btnCreate.BorderSpacing.Bottom := 6;
    btnCreate.OnClick := @btnCreateClick;

    { 3. Painel Inferior (Abas: PK / Generator / Trigger e Prévia DDL) }
    pgBottom := TPageControl.Create(Self);
    pgBottom.Parent := Self;
    pgBottom.Align := alBottom;
    pgBottom.Height := 230;
    pgBottom.BorderSpacing.Left := 8;
    pgBottom.BorderSpacing.Right := 8;

    tsAutoInc := TTabSheet.Create(pgBottom);
    tsAutoInc.PageControl := pgBottom;
    tsAutoInc.Caption := 'PK / Generator / Trigger (Auto-Incremento)';

    pnlAutoIncContent := TPanel.Create(Self);
    pnlAutoIncContent.Parent := tsAutoInc;
    pnlAutoIncContent.Align := alClient;
    pnlAutoIncContent.BevelOuter := bvNone;
    pnlAutoIncContent.BorderSpacing.Around := 8;

    lblPkCol := TLabel.Create(Self);
    lblPkCol.Parent := pnlAutoIncContent;
    lblPkCol.Left := 4;
    lblPkCol.Top := 8;
    lblPkCol.Caption := 'Coluna PK alvo:';

    cbPkColumn := TComboBox.Create(Self);
    cbPkColumn.Parent := pnlAutoIncContent;
    cbPkColumn.Left := 105;
    cbPkColumn.Top := 4;
    cbPkColumn.Width := 190;
    cbPkColumn.Style := csDropDownList;
    cbPkColumn.OnChange := @cbPkColumnChange;

    chkUseAutoIncrement := TCheckBox.Create(Self);
    chkUseAutoIncrement.Parent := pnlAutoIncContent;
    chkUseAutoIncrement.Left := 315;
    chkUseAutoIncrement.Top := 6;
    case FProfile.DatabaseType of
      dtMariaDB: chkUseAutoIncrement.Caption := 'Usar AUTO_INCREMENT nativo na coluna PK';
      dtPostgreSQL: chkUseAutoIncrement.Caption := 'Usar IDENTITY nativo (GENERATED BY DEFAULT AS IDENTITY)';
    else
      chkUseAutoIncrement.Caption := 'Usar IDENTITY nativo (Firebird 3+)';
    end;
    chkUseAutoIncrement.OnClick := @chkUseAutoIncrementClick;

    gbGenerator := TGroupBox.Create(Self);
    gbGenerator.Parent := pnlAutoIncContent;
    gbGenerator.Left := 4;
    gbGenerator.Top := 36;
    gbGenerator.Width := 420;
    gbGenerator.Height := 126;
    if FProfile.DatabaseType = dtFirebird then
      gbGenerator.Caption := ' Generator '
    else
      gbGenerator.Caption := ' Sequence ';

    chkCreateGenerator := TCheckBox.Create(Self);
    chkCreateGenerator.Parent := gbGenerator;
    chkCreateGenerator.Left := 10;
    chkCreateGenerator.Top := 6;
    if FProfile.DatabaseType = dtFirebird then
      chkCreateGenerator.Caption := 'Criar Generator para PK'
    else
      chkCreateGenerator.Caption := 'Criar Sequence para PK';
    chkCreateGenerator.Checked := (FProfile.DatabaseType = dtFirebird);
    chkCreateGenerator.OnClick := @chkCreateGeneratorClick;

    lblGenName := TLabel.Create(Self);
    lblGenName.Parent := gbGenerator;
    lblGenName.Left := 10;
    lblGenName.Top := 34;
    if FProfile.DatabaseType = dtFirebird then
      lblGenName.Caption := 'Nome do Generator:'
    else
      lblGenName.Caption := 'Nome da Sequence:';

    edtGeneratorName := TEdit.Create(Self);
    edtGeneratorName.Parent := gbGenerator;
    edtGeneratorName.Left := 135;
    edtGeneratorName.Top := 30;
    edtGeneratorName.Width := 270;
    edtGeneratorName.OnChange := @edtGeneratorNameChange;

    lblGenInitial := TLabel.Create(Self);
    lblGenInitial.Parent := gbGenerator;
    lblGenInitial.Left := 10;
    lblGenInitial.Top := 66;
    lblGenInitial.Caption := 'Valor Inicial:';

    spnGenInitialValue := TSpinEdit.Create(Self);
    spnGenInitialValue.Parent := gbGenerator;
    spnGenInitialValue.Left := 135;
    spnGenInitialValue.Top := 62;
    spnGenInitialValue.Width := 110;
    spnGenInitialValue.MinValue := 0;
    spnGenInitialValue.MaxValue := 2147483647;
    if FProfile.DatabaseType = dtFirebird then
      spnGenInitialValue.Value := 0
    else
      spnGenInitialValue.Value := 1;
    spnGenInitialValue.OnChange := @spnGenInitialValueChange;

    gbTrigger := TGroupBox.Create(Self);
    gbTrigger.Parent := pnlAutoIncContent;
    gbTrigger.Left := 436;
    gbTrigger.Top := 36;
    gbTrigger.Width := 440;
    gbTrigger.Height := 126;
    gbTrigger.Anchors := [akLeft, akTop, akRight];
    gbTrigger.Caption := ' Trigger (BEFORE INSERT) ';

    chkCreateTrigger := TCheckBox.Create(Self);
    chkCreateTrigger.Parent := gbTrigger;
    chkCreateTrigger.Left := 10;
    chkCreateTrigger.Top := 6;
    chkCreateTrigger.Caption := 'Criar Trigger BEFORE INSERT para preencher a PK';
    chkCreateTrigger.Checked := (FProfile.DatabaseType = dtFirebird);
    chkCreateTrigger.OnClick := @chkCreateTriggerClick;

    lblTrigName := TLabel.Create(Self);
    lblTrigName.Parent := gbTrigger;
    lblTrigName.Left := 10;
    lblTrigName.Top := 34;
    lblTrigName.Caption := 'Nome da Trigger:';

    edtTriggerName := TEdit.Create(Self);
    edtTriggerName.Parent := gbTrigger;
    edtTriggerName.Left := 145;
    edtTriggerName.Top := 30;
    edtTriggerName.Width := 280;
    edtTriggerName.Anchors := [akLeft, akTop, akRight];
    edtTriggerName.OnChange := @edtTriggerNameChange;

    lblTrigFuncName := TLabel.Create(Self);
    lblTrigFuncName.Parent := gbTrigger;
    lblTrigFuncName.Left := 10;
    lblTrigFuncName.Top := 66;
    lblTrigFuncName.Caption := 'Função da Trigger (PG):';
    lblTrigFuncName.Visible := (FProfile.DatabaseType = dtPostgreSQL);

    edtTriggerFuncName := TEdit.Create(Self);
    edtTriggerFuncName.Parent := gbTrigger;
    edtTriggerFuncName.Left := 145;
    edtTriggerFuncName.Top := 62;
    edtTriggerFuncName.Width := 280;
    edtTriggerFuncName.Anchors := [akLeft, akTop, akRight];
    edtTriggerFuncName.Visible := (FProfile.DatabaseType = dtPostgreSQL);
    edtTriggerFuncName.OnChange := @edtTriggerFuncNameChange;

    lblAutoIncHint := TLabel.Create(Self);
    lblAutoIncHint.Parent := pnlAutoIncContent;
    lblAutoIncHint.Left := 4;
    lblAutoIncHint.Top := 168;
    lblAutoIncHint.Font.Color := clGrayText;
    case FProfile.DatabaseType of
      dtFirebird:
        lblAutoIncHint.Caption := 'IBExpert: marca PK + cria Generator + cria Trigger BEFORE INSERT com GEN_ID(..., 1).';
      dtPostgreSQL:
        lblAutoIncHint.Caption := 'PostgreSQL: use IDENTITY nativo ou Sequence + Trigger Function (plpgsql) + Trigger BEFORE INSERT.';
      dtMariaDB:
        lblAutoIncHint.Caption := 'MariaDB: use AUTO_INCREMENT nativo ou Sequence + Trigger BEFORE INSERT (NEXT VALUE FOR).';
    end;

    { Aba Prévia DDL }
    tsPreview := TTabSheet.Create(pgBottom);
    tsPreview.PageControl := pgBottom;
    tsPreview.Caption := 'Prévia do DDL (SQL)';

    pnlPreviewBar := TFlowPanel.Create(Self);
    pnlPreviewBar.Parent := tsPreview;
    pnlPreviewBar.Align := alTop;
    pnlPreviewBar.AutoSize := True;
    pnlPreviewBar.BevelOuter := bvNone;
    pnlPreviewBar.BorderSpacing.Around := 4;

    btnCopyDDL := TButton.Create(Self);
    btnCopyDDL.Parent := pnlPreviewBar;
    btnCopyDDL.Caption := 'Copiar DDL';
    btnCopyDDL.AutoSize := True;
    btnCopyDDL.OnClick := @btnCopyDDLClick;

    btnOpenInSql := TButton.Create(Self);
    btnOpenInSql.Parent := pnlPreviewBar;
    btnOpenInSql.Caption := 'Abrir no Editor SQL';
    btnOpenInSql.AutoSize := True;
    btnOpenInSql.Visible := Assigned(FOnOpenSqlScript);
    btnOpenInSql.OnClick := @btnOpenInSqlClick;

    SynSqlSyn := TSynSQLSyn.Create(Self);
    case FProfile.DatabaseType of
      dtFirebird: SynSqlSyn.SQLDialect := sqlFirebird40;
      dtPostgreSQL: SynSqlSyn.SQLDialect := sqlPostgres;
      dtMariaDB: SynSqlSyn.SQLDialect := sqlMySQL;
    end;

    SynPreview := TSynEdit.Create(Self);
    SynPreview.Parent := tsPreview;
    SynPreview.Align := alClient;
    SynPreview.ReadOnly := True;
    SynPreview.Highlighter := SynSqlSyn;
    SynPreview.Gutter.Visible := True;
    {$IFDEF UNIX}
    SynPreview.Font.Name := 'Monospace';
    {$ELSE}
    SynPreview.Font.Name := 'Consolas';
    {$ENDIF}
    SynPreview.Font.Size := 10;

    splCenter := TSplitter.Create(Self);
    splCenter.Parent := Self;
    splCenter.Align := alBottom;
    splCenter.Height := 5;

    { 4. Área de Campos }
    pnlFieldsSection := TPanel.Create(Self);
    pnlFieldsSection.Parent := Self;
    pnlFieldsSection.Align := alClient;
    pnlFieldsSection.BevelOuter := bvNone;
    pnlFieldsSection.BorderSpacing.Left := 8;
    pnlFieldsSection.BorderSpacing.Right := 8;

    pnlFieldsBar := TFlowPanel.Create(Self);
    pnlFieldsBar.Parent := pnlFieldsSection;
    pnlFieldsBar.Align := alTop;
    pnlFieldsBar.AutoSize := True;
    pnlFieldsBar.BevelOuter := bvNone;
    pnlFieldsBar.BorderSpacing.Bottom := 4;

    btnAddIdPk := TButton.Create(Self);
    btnAddIdPk.Parent := pnlFieldsBar;
    btnAddIdPk.Caption := '+ Campo ID (PK)';
    btnAddIdPk.AutoSize := True;
    btnAddIdPk.OnClick := @btnAddIdPkClick;

    btnAddField := TButton.Create(Self);
    btnAddField.Parent := pnlFieldsBar;
    btnAddField.Caption := '+ Adicionar Campo';
    btnAddField.AutoSize := True;
    btnAddField.OnClick := @btnAddFieldClick;

    btnEditField := TButton.Create(Self);
    btnEditField.Parent := pnlFieldsBar;
    btnEditField.Caption := 'Editar Campo';
    btnEditField.AutoSize := True;
    btnEditField.OnClick := @btnEditFieldClick;

    btnRemoveField := TButton.Create(Self);
    btnRemoveField.Parent := pnlFieldsBar;
    btnRemoveField.Caption := 'Remover Campo';
    btnRemoveField.AutoSize := True;
    btnRemoveField.OnClick := @btnRemoveFieldClick;

    btnMoveUp := TButton.Create(Self);
    btnMoveUp.Parent := pnlFieldsBar;
    btnMoveUp.Caption := '▲ Subir';
    btnMoveUp.AutoSize := True;
    btnMoveUp.OnClick := @btnMoveUpClick;

    btnMoveDown := TButton.Create(Self);
    btnMoveDown.Parent := pnlFieldsBar;
    btnMoveDown.Caption := '▼ Descer';
    btnMoveDown.AutoSize := True;
    btnMoveDown.OnClick := @btnMoveDownClick;

    grdFields := TStringGrid.Create(Self);
    grdFields.Parent := pnlFieldsSection;
    grdFields.Align := alClient;
    grdFields.ColCount := 7;
    grdFields.RowCount := 1;
    grdFields.FixedCols := 1;
    grdFields.FixedRows := 1;
    grdFields.Options := [goFixedVertLine, goFixedHorzLine, goVertLine, goHorzLine,
      goColSizing, goEditing, goTabs, goThumbTracking];
    grdFields.DefaultRowHeight := 24;

    grdFields.Cells[COL_IDX_NUM, 0] := '#';
    grdFields.Cells[COL_IDX_NAME, 0] := 'Nome do Campo';
    grdFields.Cells[COL_IDX_TYPE, 0] := 'Tipo de Dados';
    grdFields.Cells[COL_IDX_NOTNULL, 0] := 'Not Null';
    grdFields.Cells[COL_IDX_PK, 0] := 'PK';
    grdFields.Cells[COL_IDX_DEFAULT, 0] := 'Valor Padrão';
    grdFields.Cells[COL_IDX_DESC, 0] := 'Descrição';

    grdFields.ColWidths[COL_IDX_NUM] := 34;
    grdFields.ColWidths[COL_IDX_NAME] := 175;
    grdFields.ColWidths[COL_IDX_TYPE] := 170;
    grdFields.ColWidths[COL_IDX_NOTNULL] := 70;
    grdFields.ColWidths[COL_IDX_PK] := 50;
    grdFields.ColWidths[COL_IDX_DEFAULT] := 130;
    grdFields.ColWidths[COL_IDX_DESC] := 210;

    grdFields.Columns.Clear;
    { Configura colunas explicitamente para picklist no Tipo e readOnly nas colunas checkbox }
    while grdFields.Columns.Count < 7 do
      grdFields.Columns.Add;
    grdFields.Columns[COL_IDX_NUM].ReadOnly := True;
    grdFields.Columns[COL_IDX_NUM].Title.Caption := '#';
    grdFields.Columns[COL_IDX_NUM].Width := 34;
    grdFields.Columns[COL_IDX_NAME].Title.Caption := 'Nome do Campo';
    grdFields.Columns[COL_IDX_NAME].Width := 175;
    grdFields.Columns[COL_IDX_TYPE].Title.Caption := 'Tipo de Dados';
    grdFields.Columns[COL_IDX_TYPE].Width := 170;
    grdFields.Columns[COL_IDX_TYPE].ButtonStyle := cbsPickList;
    grdFields.Columns[COL_IDX_NOTNULL].Title.Caption := 'Not Null';
    grdFields.Columns[COL_IDX_NOTNULL].Width := 70;
    grdFields.Columns[COL_IDX_NOTNULL].ReadOnly := True;
    grdFields.Columns[COL_IDX_PK].Title.Caption := 'PK';
    grdFields.Columns[COL_IDX_PK].Width := 50;
    grdFields.Columns[COL_IDX_PK].ReadOnly := True;
    grdFields.Columns[COL_IDX_DEFAULT].Title.Caption := 'Valor Padrão';
    grdFields.Columns[COL_IDX_DEFAULT].Width := 130;
    grdFields.Columns[COL_IDX_DESC].Title.Caption := 'Descrição';
    grdFields.Columns[COL_IDX_DESC].Width := 210;

    PopulateTypePickList;

    grdFields.OnDrawCell := @grdFieldsDrawCell;
    grdFields.OnMouseDown := @grdFieldsMouseDown;
    grdFields.OnKeyDown := @grdFieldsKeyDown;
    grdFields.OnSelectEditor := @grdFieldsSelectEditor;
    grdFields.OnSetEditText := @grdFieldsSetEditText;
    grdFields.OnDblClick := @grdFieldsDblClick;

    { Campo ID padrão inicial }
    SetLength(FColumns, 1);
    FColumns[0].ColumnName := NormalizeObjName('ID');
    FColumns[0].DataType := DefaultIdType;
    FColumns[0].NotNull := True;
    FColumns[0].IsPrimaryKey := True;
    FColumns[0].DefaultValue := '';
    FColumns[0].Description := '';

    UpdateSuggestedNames;
    RefreshFieldsGrid;
    RefreshPkColumnCombo;
    UpdateAutoIncControlsState;
  finally
    FUpdatingUI := False;
  end;
  RefreshPreviewDDL;
  ActiveControl := edtTableName;
end;

procedure TNewTableForm.PopulateTypePickList;
begin
  if (grdFields <> nil) and (grdFields.Columns.Count > COL_IDX_TYPE) then
    FillDataTypeItems(FProfile.DatabaseType, grdFields.Columns[COL_IDX_TYPE].PickList);
end;

procedure TNewTableForm.UpdateSuggestedNames;
var
  Tbl, BaseUpper, BaseLower: string;
  WasUpdating: Boolean;
begin
  Tbl := Trim(edtTableName.Text);
  if Tbl = '' then
    Tbl := 'TABELA';
  BaseUpper := UpperCase(Tbl);
  BaseLower := LowerCase(Tbl);

  WasUpdating := FUpdatingUI;
  FUpdatingUI := True;
  try
    if not FPkNameManuallyEdited then
    begin
      if FProfile.DatabaseType = dtFirebird then
        edtPkName.Text := 'PK_' + BaseUpper
      else
        edtPkName.Text := 'pk_' + BaseLower;
    end;

    if not FGenNameManuallyEdited then
    begin
      if FProfile.DatabaseType = dtFirebird then
        edtGeneratorName.Text := 'GEN_' + BaseUpper + '_ID'
      else
        edtGeneratorName.Text := 'seq_' + BaseLower + '_id';
    end;

    if not FTrigNameManuallyEdited then
    begin
      if FProfile.DatabaseType = dtFirebird then
        edtTriggerName.Text := BaseUpper + '_BI'
      else
        edtTriggerName.Text := 'trg_' + BaseLower + '_bi';
    end;

    if not FFuncNameManuallyEdited then
      edtTriggerFuncName.Text := 'fn_trg_' + BaseLower + '_bi';
  finally
    FUpdatingUI := WasUpdating;
  end;
end;

procedure TNewTableForm.RefreshFieldsGrid;
var
  I, PrevRow: Integer;
begin
  if grdFields = nil then
    Exit;
  PrevRow := grdFields.Row;
  grdFields.RowCount := Length(FColumns) + 1;
  for I := 0 to High(FColumns) do
  begin
    grdFields.Cells[COL_IDX_NUM, I + 1] := IntToStr(I + 1);
    grdFields.Cells[COL_IDX_NAME, I + 1] := FColumns[I].ColumnName;
    grdFields.Cells[COL_IDX_TYPE, I + 1] := FColumns[I].DataType;
    if FColumns[I].NotNull then
      grdFields.Cells[COL_IDX_NOTNULL, I + 1] := '1'
    else
      grdFields.Cells[COL_IDX_NOTNULL, I + 1] := '0';
    if FColumns[I].IsPrimaryKey then
      grdFields.Cells[COL_IDX_PK, I + 1] := '1'
    else
      grdFields.Cells[COL_IDX_PK, I + 1] := '0';
    grdFields.Cells[COL_IDX_DEFAULT, I + 1] := FColumns[I].DefaultValue;
    grdFields.Cells[COL_IDX_DESC, I + 1] := FColumns[I].Description;
  end;
  if (PrevRow >= 1) and (PrevRow < grdFields.RowCount) then
    grdFields.Row := PrevRow
  else if grdFields.RowCount > 1 then
    grdFields.Row := 1;
  grdFields.Invalidate;
end;

procedure TNewTableForm.RefreshPkColumnCombo;
var
  I, Idx: Integer;
  PrevText: string;
  WasUpdating: Boolean;
begin
  if cbPkColumn = nil then
    Exit;
  WasUpdating := FUpdatingUI;
  FUpdatingUI := True;
  try
    PrevText := cbPkColumn.Text;
    cbPkColumn.Items.Clear;
    for I := 0 to High(FColumns) do
    begin
      if FColumns[I].IsPrimaryKey and (Trim(FColumns[I].ColumnName) <> '') then
        cbPkColumn.Items.Add(Trim(FColumns[I].ColumnName));
    end;
    if cbPkColumn.Items.Count > 0 then
    begin
      Idx := cbPkColumn.Items.IndexOf(PrevText);
      if Idx >= 0 then
        cbPkColumn.ItemIndex := Idx
      else
        cbPkColumn.ItemIndex := 0;
    end;
  finally
    FUpdatingUI := WasUpdating;
  end;
end;

procedure TNewTableForm.UpdateAutoIncControlsState;
var
  HasPk, UseNative: Boolean;
begin
  HasPk := (cbPkColumn.Items.Count > 0);
  UseNative := chkUseAutoIncrement.Checked;

  cbPkColumn.Enabled := HasPk;
  chkUseAutoIncrement.Enabled := HasPk;

  chkCreateGenerator.Enabled := HasPk and (not UseNative);
  edtGeneratorName.Enabled := HasPk and (not UseNative) and chkCreateGenerator.Checked;
  spnGenInitialValue.Enabled := HasPk and (not UseNative) and chkCreateGenerator.Checked;

  chkCreateTrigger.Enabled := HasPk and (not UseNative);
  edtTriggerName.Enabled := HasPk and (not UseNative) and chkCreateTrigger.Checked;
  edtTriggerFuncName.Enabled := HasPk and (not UseNative) and chkCreateTrigger.Checked and (FProfile.DatabaseType = dtPostgreSQL);
end;

function TNewTableForm.BuildStructureFromUI(
  const AStructure: TTableStructure;
  out AAutoInc: TNewTableAutoIncOptions
): Boolean;
var
  I: Integer;
  PkCols: string;
begin
  Result := False;
  AAutoInc := Default(TNewTableAutoIncOptions);
  if AStructure = nil then
    Exit;

  AStructure.Clear;
  AStructure.TableName := Trim(edtTableName.Text);
  AStructure.PrimaryKeyName := Trim(edtPkName.Text);

  PkCols := '';
  SetLength(AStructure.Columns, Length(FColumns));
  for I := 0 to High(FColumns) do
  begin
    AStructure.Columns[I] := Default(TTableColumnInfo);
    AStructure.Columns[I].Position := I + 1;
    AStructure.Columns[I].ColumnName := Trim(FColumns[I].ColumnName);
    AStructure.Columns[I].DataType := Trim(FColumns[I].DataType);
    AStructure.Columns[I].DefaultValue := Trim(FColumns[I].DefaultValue);
    AStructure.Columns[I].Description := Trim(FColumns[I].Description);
    AStructure.Columns[I].NotNull := FColumns[I].NotNull or FColumns[I].IsPrimaryKey;
    AStructure.Columns[I].IsPrimaryKey := FColumns[I].IsPrimaryKey;

    if FColumns[I].IsPrimaryKey and (AStructure.Columns[I].ColumnName <> '') then
    begin
      if PkCols <> '' then
        PkCols := PkCols + ', ';
      PkCols := PkCols + AStructure.Columns[I].ColumnName;
    end;
  end;
  AStructure.PrimaryKeyColumns := PkCols;

  if cbPkColumn.ItemIndex >= 0 then
    AAutoInc.PrimaryKeyColumn := Trim(cbPkColumn.Text)
  else if cbPkColumn.Items.Count > 0 then
    AAutoInc.PrimaryKeyColumn := Trim(cbPkColumn.Items[0]);

  AAutoInc.UseAutoIncrement := chkUseAutoIncrement.Checked and (AAutoInc.PrimaryKeyColumn <> '');
  if not AAutoInc.UseAutoIncrement then
  begin
    AAutoInc.CreateGenerator := chkCreateGenerator.Checked and (AAutoInc.PrimaryKeyColumn <> '');
    AAutoInc.GeneratorName := Trim(edtGeneratorName.Text);
    AAutoInc.GeneratorInitialValue := spnGenInitialValue.Value;
    AAutoInc.CreateTrigger := chkCreateTrigger.Checked and (AAutoInc.PrimaryKeyColumn <> '');
    AAutoInc.TriggerName := Trim(edtTriggerName.Text);
    AAutoInc.TriggerFunctionName := Trim(edtTriggerFuncName.Text);
  end;

  Result := (AStructure.TableName <> '') and (Length(AStructure.Columns) > 0);
end;

procedure TNewTableForm.RefreshPreviewDDL;
var
  Struct: TTableStructure;
  AutoInc: TNewTableAutoIncOptions;
  Stmts: TStringList;
begin
  if FUpdatingUI or (SynPreview = nil) then
    Exit;

  Struct := TTableStructure.Create;
  Stmts := TStringList.Create;
  try
    if BuildStructureFromUI(Struct, AutoInc) then
    begin
      BuildCreateTableStatements(FProfile.DatabaseType, Struct, AutoInc, Stmts);
      SynPreview.Text := FormatCreateTablePreviewScript(FProfile.DatabaseType, Stmts);
    end
    else
      SynPreview.Text := '-- Informe o nome da tabela e adicione pelo menos um campo.';
  finally
    Stmts.Free;
    Struct.Free;
  end;
end;

function TNewTableForm.ShowFieldModal(const AIsEdit: Boolean; var ADraft: TNewTableColumnDraft): Boolean;
var
  Dlg: TForm;
  PnlIn, PnlBtns: TPanel;
  EdtName, EdtDefault, EdtDesc: TEdit;
  CbType: TComboBox;
  ChkNotNull, ChkPK: TCheckBox;
  BtnOk, BtnCancelDlg: TButton;
  Lbl: TLabel;
begin
  Result := False;
  Dlg := TForm.CreateNew(Self);
  try
    Dlg.BorderStyle := bsDialog;
    Dlg.Position := poOwnerFormCenter;
    Dlg.Width := 440;
    Dlg.Height := 365;
    if AIsEdit then
      Dlg.Caption := 'Editar Campo'
    else
      Dlg.Caption := 'Adicionar Campo';

    PnlIn := TPanel.Create(Dlg);
    PnlIn.Parent := Dlg;
    PnlIn.Align := alClient;
    PnlIn.BevelOuter := bvNone;
    PnlIn.BorderSpacing.Around := 12;

    Lbl := TLabel.Create(Dlg);
    Lbl.Parent := PnlIn;
    Lbl.Align := alTop;
    Lbl.Caption := 'Nome do Campo:';

    EdtName := TEdit.Create(Dlg);
    EdtName.Parent := PnlIn;
    EdtName.Align := alTop;
    EdtName.BorderSpacing.Top := 3;
    EdtName.BorderSpacing.Bottom := 8;
    EdtName.Text := ADraft.ColumnName;

    Lbl := TLabel.Create(Dlg);
    Lbl.Parent := PnlIn;
    Lbl.Align := alTop;
    Lbl.Caption := 'Tipo de Dados:';

    CbType := TComboBox.Create(Dlg);
    CbType.Parent := PnlIn;
    CbType.Align := alTop;
    CbType.Style := csDropDown;
    CbType.BorderSpacing.Top := 3;
    CbType.BorderSpacing.Bottom := 8;
    FillDataTypeItems(FProfile.DatabaseType, CbType.Items);
    CbType.Text := ADraft.DataType;

    Lbl := TLabel.Create(Dlg);
    Lbl.Parent := PnlIn;
    Lbl.Align := alTop;
    Lbl.Caption := 'Valor Padrão (opcional):';

    EdtDefault := TEdit.Create(Dlg);
    EdtDefault.Parent := PnlIn;
    EdtDefault.Align := alTop;
    EdtDefault.BorderSpacing.Top := 3;
    EdtDefault.BorderSpacing.Bottom := 8;
    EdtDefault.Text := ADraft.DefaultValue;

    Lbl := TLabel.Create(Dlg);
    Lbl.Parent := PnlIn;
    Lbl.Align := alTop;
    Lbl.Caption := 'Descrição / Comentário (opcional):';

    EdtDesc := TEdit.Create(Dlg);
    EdtDesc.Parent := PnlIn;
    EdtDesc.Align := alTop;
    EdtDesc.BorderSpacing.Top := 3;
    EdtDesc.BorderSpacing.Bottom := 10;
    EdtDesc.Text := ADraft.Description;

    ChkNotNull := TCheckBox.Create(Dlg);
    ChkNotNull.Parent := PnlIn;
    ChkNotNull.Align := alTop;
    ChkNotNull.Caption := 'NOT NULL (Obrigatório)';
    ChkNotNull.Checked := ADraft.NotNull;
    ChkNotNull.BorderSpacing.Bottom := 4;

    ChkPK := TCheckBox.Create(Dlg);
    ChkPK.Parent := PnlIn;
    ChkPK.Align := alTop;
    ChkPK.Caption := 'Chave Primária (PK)';
    ChkPK.Checked := ADraft.IsPrimaryKey;

    PnlBtns := TPanel.Create(Dlg);
    PnlBtns.Parent := Dlg;
    PnlBtns.Align := alBottom;
    PnlBtns.Height := 44;
    PnlBtns.BevelOuter := bvNone;
    PnlBtns.BorderSpacing.Around := 8;

    BtnCancelDlg := TButton.Create(Dlg);
    BtnCancelDlg.Parent := PnlBtns;
    BtnCancelDlg.Align := alRight;
    BtnCancelDlg.Cancel := True;
    BtnCancelDlg.ModalResult := mrCancel;
    BtnCancelDlg.Caption := 'Cancelar';
    BtnCancelDlg.Constraints.MinWidth := 90;
    BtnCancelDlg.BorderSpacing.Left := 8;

    BtnOk := TButton.Create(Dlg);
    BtnOk.Parent := PnlBtns;
    BtnOk.Align := alRight;
    BtnOk.Default := True;
    BtnOk.ModalResult := mrOk;
    BtnOk.Caption := 'Confirmar';
    BtnOk.Constraints.MinWidth := 100;

    Dlg.ActiveControl := EdtName;
    if Dlg.ShowModal = mrOk then
    begin
      if Trim(EdtName.Text) = '' then
      begin
        MessageDlg('Aviso', 'Informe o nome do campo.', mtWarning, [mbOK], 0);
        Exit;
      end;
      if Trim(CbType.Text) = '' then
      begin
        MessageDlg('Aviso', 'Informe o tipo de dados.', mtWarning, [mbOK], 0);
        Exit;
      end;
      ADraft.ColumnName := Trim(EdtName.Text);
      ADraft.DataType := Trim(CbType.Text);
      ADraft.DefaultValue := Trim(EdtDefault.Text);
      ADraft.Description := Trim(EdtDesc.Text);
      ADraft.IsPrimaryKey := ChkPK.Checked;
      ADraft.NotNull := ChkNotNull.Checked or ChkPK.Checked;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

procedure TNewTableForm.edtTableNameChange(Sender: TObject);
begin
  if FUpdatingUI then
    Exit;
  UpdateSuggestedNames;
  RefreshPreviewDDL;
end;

procedure TNewTableForm.edtPkNameChange(Sender: TObject);
begin
  if FUpdatingUI then
    Exit;
  FPkNameManuallyEdited := True;
  RefreshPreviewDDL;
end;

procedure TNewTableForm.edtGeneratorNameChange(Sender: TObject);
begin
  if FUpdatingUI then
    Exit;
  FGenNameManuallyEdited := True;
  RefreshPreviewDDL;
end;

procedure TNewTableForm.edtTriggerNameChange(Sender: TObject);
begin
  if FUpdatingUI then
    Exit;
  FTrigNameManuallyEdited := True;
  RefreshPreviewDDL;
end;

procedure TNewTableForm.edtTriggerFuncNameChange(Sender: TObject);
begin
  if FUpdatingUI then
    Exit;
  FFuncNameManuallyEdited := True;
  RefreshPreviewDDL;
end;

procedure TNewTableForm.chkUseAutoIncrementClick(Sender: TObject);
begin
  if FUpdatingUI then
    Exit;
  if chkUseAutoIncrement.Checked then
  begin
    FUpdatingUI := True;
    try
      chkCreateGenerator.Checked := False;
      chkCreateTrigger.Checked := False;
    finally
      FUpdatingUI := False;
    end;
  end;
  UpdateAutoIncControlsState;
  RefreshPreviewDDL;
end;

procedure TNewTableForm.chkCreateGeneratorClick(Sender: TObject);
begin
  if FUpdatingUI then
    Exit;
  if chkCreateGenerator.Checked then
  begin
    FUpdatingUI := True;
    try
      chkUseAutoIncrement.Checked := False;
    finally
      FUpdatingUI := False;
    end;
  end;
  UpdateAutoIncControlsState;
  RefreshPreviewDDL;
end;

procedure TNewTableForm.chkCreateTriggerClick(Sender: TObject);
begin
  if FUpdatingUI then
    Exit;
  if chkCreateTrigger.Checked then
  begin
    FUpdatingUI := True;
    try
      chkUseAutoIncrement.Checked := False;
    finally
      FUpdatingUI := False;
    end;
  end;
  UpdateAutoIncControlsState;
  RefreshPreviewDDL;
end;

procedure TNewTableForm.cbPkColumnChange(Sender: TObject);
begin
  if FUpdatingUI then
    Exit;
  RefreshPreviewDDL;
end;

procedure TNewTableForm.spnGenInitialValueChange(Sender: TObject);
begin
  if FUpdatingUI then
    Exit;
  RefreshPreviewDDL;
end;

procedure TNewTableForm.btnAddIdPkClick(Sender: TObject);
var
  I, N: Integer;
  IdName: string;
begin
  IdName := NormalizeObjName('ID');
  for I := 0 to High(FColumns) do
  begin
    if SameText(FColumns[I].ColumnName, IdName) then
    begin
      FColumns[I].IsPrimaryKey := True;
      FColumns[I].NotNull := True;
      RefreshFieldsGrid;
      RefreshPkColumnCombo;
      UpdateAutoIncControlsState;
      RefreshPreviewDDL;
      Exit;
    end;
  end;

  N := Length(FColumns);
  SetLength(FColumns, N + 1);
  for I := N downto 1 do
    FColumns[I] := FColumns[I - 1];
  FColumns[0] := Default(TNewTableColumnDraft);
  FColumns[0].ColumnName := IdName;
  FColumns[0].DataType := DefaultIdType;
  FColumns[0].NotNull := True;
  FColumns[0].IsPrimaryKey := True;

  RefreshFieldsGrid;
  grdFields.Row := 1;
  RefreshPkColumnCombo;
  UpdateAutoIncControlsState;
  RefreshPreviewDDL;
end;

procedure TNewTableForm.btnAddFieldClick(Sender: TObject);
var
  Draft: TNewTableColumnDraft;
  N: Integer;
begin
  Draft := Default(TNewTableColumnDraft);
  Draft.ColumnName := NormalizeObjName(Format('CAMPO_%d', [Length(FColumns) + 1]));
  Draft.DataType := DefaultStringType;
  if ShowFieldModal(False, Draft) then
  begin
    N := Length(FColumns);
    SetLength(FColumns, N + 1);
    FColumns[N] := Draft;
    RefreshFieldsGrid;
    grdFields.Row := N + 1;
    RefreshPkColumnCombo;
    UpdateAutoIncControlsState;
    RefreshPreviewDDL;
  end;
end;

procedure TNewTableForm.btnEditFieldClick(Sender: TObject);
var
  Idx: Integer;
  Draft: TNewTableColumnDraft;
begin
  Idx := grdFields.Row - 1;
  if (Idx < 0) or (Idx > High(FColumns)) then
    Exit;
  Draft := FColumns[Idx];
  if ShowFieldModal(True, Draft) then
  begin
    FColumns[Idx] := Draft;
    RefreshFieldsGrid;
    RefreshPkColumnCombo;
    UpdateAutoIncControlsState;
    RefreshPreviewDDL;
  end;
end;

procedure TNewTableForm.btnRemoveFieldClick(Sender: TObject);
var
  Idx, I: Integer;
begin
  Idx := grdFields.Row - 1;
  if (Idx < 0) or (Idx > High(FColumns)) then
    Exit;
  for I := Idx to High(FColumns) - 1 do
    FColumns[I] := FColumns[I + 1];
  SetLength(FColumns, Length(FColumns) - 1);
  RefreshFieldsGrid;
  RefreshPkColumnCombo;
  UpdateAutoIncControlsState;
  RefreshPreviewDDL;
end;

procedure TNewTableForm.btnMoveUpClick(Sender: TObject);
var
  Idx: Integer;
  Tmp: TNewTableColumnDraft;
begin
  Idx := grdFields.Row - 1;
  if (Idx <= 0) or (Idx > High(FColumns)) then
    Exit;
  Tmp := FColumns[Idx - 1];
  FColumns[Idx - 1] := FColumns[Idx];
  FColumns[Idx] := Tmp;
  RefreshFieldsGrid;
  grdFields.Row := Idx;
  RefreshPkColumnCombo;
  RefreshPreviewDDL;
end;

procedure TNewTableForm.btnMoveDownClick(Sender: TObject);
var
  Idx: Integer;
  Tmp: TNewTableColumnDraft;
begin
  Idx := grdFields.Row - 1;
  if (Idx < 0) or (Idx >= High(FColumns)) then
    Exit;
  Tmp := FColumns[Idx + 1];
  FColumns[Idx + 1] := FColumns[Idx];
  FColumns[Idx] := Tmp;
  RefreshFieldsGrid;
  grdFields.Row := Idx + 2;
  RefreshPkColumnCombo;
  RefreshPreviewDDL;
end;

procedure TNewTableForm.grdFieldsDrawCell(
  Sender: TObject;
  aCol, aRow: Integer;
  aRect: TRect;
  aState: TGridDrawState
);
var
  Checked: Boolean;
  BoxSize, BX, BY: Integer;
  BoxRect: TRect;
  Idx: Integer;
begin
  if (aRow < 1) or not (aCol in [COL_IDX_NOTNULL, COL_IDX_PK]) then
    Exit;
  Idx := aRow - 1;
  if (Idx < 0) or (Idx > High(FColumns)) then
    Exit;

  if aCol = COL_IDX_NOTNULL then
    Checked := FColumns[Idx].NotNull
  else
    Checked := FColumns[Idx].IsPrimaryKey;

  if gdSelected in aState then
    grdFields.Canvas.Brush.Color := grdFields.SelectedColor
  else
    grdFields.Canvas.Brush.Color := grdFields.Color;
  grdFields.Canvas.FillRect(aRect);

  BoxSize := 14;
  BX := aRect.Left + (aRect.Width - BoxSize) div 2;
  BY := aRect.Top + (aRect.Height - BoxSize) div 2;
  BoxRect := Rect(BX, BY, BX + BoxSize, BY + BoxSize);

  grdFields.Canvas.Pen.Color := clWindowText;
  grdFields.Canvas.Brush.Color := clWindow;
  grdFields.Canvas.Rectangle(BoxRect);

  if Checked then
  begin
    grdFields.Canvas.Pen.Width := 2;
    grdFields.Canvas.MoveTo(BX + 3, BY + 7);
    grdFields.Canvas.LineTo(BX + 6, BY + 10);
    grdFields.Canvas.LineTo(BX + 11, BY + 4);
    grdFields.Canvas.Pen.Width := 1;
  end;
end;

procedure TNewTableForm.grdFieldsMouseDown(
  Sender: TObject;
  Button: TMouseButton;
  Shift: TShiftState;
  X, Y: Integer
);
var
  ACol, ARow, Idx: Integer;
begin
  if Button <> mbLeft then
    Exit;
  grdFields.MouseToCell(X, Y, ACol, ARow);
  if (ARow < 1) or not (ACol in [COL_IDX_NOTNULL, COL_IDX_PK]) then
    Exit;
  Idx := ARow - 1;
  if (Idx < 0) or (Idx > High(FColumns)) then
    Exit;

  if ACol = COL_IDX_NOTNULL then
    FColumns[Idx].NotNull := not FColumns[Idx].NotNull
  else
  begin
    FColumns[Idx].IsPrimaryKey := not FColumns[Idx].IsPrimaryKey;
    if FColumns[Idx].IsPrimaryKey then
      FColumns[Idx].NotNull := True;
  end;

  RefreshFieldsGrid;
  RefreshPkColumnCombo;
  UpdateAutoIncControlsState;
  RefreshPreviewDDL;
end;

procedure TNewTableForm.grdFieldsKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  Idx: Integer;
begin
  if (Key = VK_SPACE) and (grdFields.Row >= 1) and (grdFields.Col in [COL_IDX_NOTNULL, COL_IDX_PK]) then
  begin
    Idx := grdFields.Row - 1;
    if (Idx >= 0) and (Idx <= High(FColumns)) then
    begin
      if grdFields.Col = COL_IDX_NOTNULL then
        FColumns[Idx].NotNull := not FColumns[Idx].NotNull
      else
      begin
        FColumns[Idx].IsPrimaryKey := not FColumns[Idx].IsPrimaryKey;
        if FColumns[Idx].IsPrimaryKey then
          FColumns[Idx].NotNull := True;
      end;
      RefreshFieldsGrid;
      RefreshPkColumnCombo;
      UpdateAutoIncControlsState;
      RefreshPreviewDDL;
      Key := 0;
    end;
  end;
end;

procedure TNewTableForm.grdFieldsSelectEditor(
  Sender: TObject;
  aCol, aRow: Integer;
  var Editor: TWinControl
);
begin
  if aCol in [COL_IDX_NOTNULL, COL_IDX_PK] then
    Editor := nil;
end;

procedure TNewTableForm.grdFieldsSetEditText(
  Sender: TObject;
  aCol, aRow: Integer;
  const Value: string
);
var
  Idx: Integer;
begin
  if FUpdatingUI or (aRow < 1) then
    Exit;
  Idx := aRow - 1;
  if (Idx < 0) or (Idx > High(FColumns)) then
    Exit;

  case aCol of
    COL_IDX_NAME:
      begin
        FColumns[Idx].ColumnName := Value;
        RefreshPkColumnCombo;
        UpdateAutoIncControlsState;
      end;
    COL_IDX_TYPE:
      FColumns[Idx].DataType := Value;
    COL_IDX_DEFAULT:
      FColumns[Idx].DefaultValue := Value;
    COL_IDX_DESC:
      FColumns[Idx].Description := Value;
  end;
  RefreshPreviewDDL;
end;

procedure TNewTableForm.grdFieldsDblClick(Sender: TObject);
begin
  if grdFields.Col in [COL_IDX_NUM, COL_IDX_NOTNULL, COL_IDX_PK] then
    Exit;
  btnEditFieldClick(Sender);
end;

procedure TNewTableForm.btnCopyDDLClick(Sender: TObject);
begin
  if SynPreview <> nil then
    Clipboard.AsText := SynPreview.Text;
end;

procedure TNewTableForm.btnOpenInSqlClick(Sender: TObject);
begin
  if Assigned(FOnOpenSqlScript) and (SynPreview <> nil) and (Trim(SynPreview.Text) <> '') then
    FOnOpenSqlScript(FProfile, 'DDL: ' + Trim(edtTableName.Text), SynPreview.Text);
end;

procedure TNewTableForm.btnCreateClick(Sender: TObject);
var
  Struct: TTableStructure;
  AutoInc: TNewTableAutoIncOptions;
  I: Integer;
  Msg: string;
begin
  if Trim(edtTableName.Text) = '' then
  begin
    MessageDlg('Validação', 'Informe o nome da tabela.', mtWarning, [mbOK], 0);
    edtTableName.SetFocus;
    Exit;
  end;

  if Length(FColumns) = 0 then
  begin
    MessageDlg('Validação', 'Adicione pelo menos um campo à tabela.', mtWarning, [mbOK], 0);
    Exit;
  end;

  for I := 0 to High(FColumns) do
  begin
    if Trim(FColumns[I].ColumnName) = '' then
    begin
      MessageDlg('Validação', Format('Informe o nome do campo na linha %d.', [I + 1]), mtWarning, [mbOK], 0);
      grdFields.Row := I + 1;
      grdFields.Col := COL_IDX_NAME;
      grdFields.SetFocus;
      Exit;
    end;
    if Trim(FColumns[I].DataType) = '' then
    begin
      MessageDlg('Validação', Format('Informe o tipo de dados do campo "%s".', [FColumns[I].ColumnName]), mtWarning, [mbOK], 0);
      grdFields.Row := I + 1;
      grdFields.Col := COL_IDX_TYPE;
      grdFields.SetFocus;
      Exit;
    end;
  end;

  Struct := TTableStructure.Create;
  try
    BuildStructureFromUI(Struct, AutoInc);

    if AutoInc.CreateTrigger and (AutoInc.TriggerName = '') then
    begin
      MessageDlg('Validação', 'Informe o nome da trigger.', mtWarning, [mbOK], 0);
      pgBottom.ActivePage := tsAutoInc;
      edtTriggerName.SetFocus;
      Exit;
    end;

    if (AutoInc.CreateGenerator or AutoInc.CreateTrigger) and (AutoInc.GeneratorName = '') then
    begin
      MessageDlg('Validação', 'Informe o nome do Generator / Sequence.', mtWarning, [mbOK], 0);
      pgBottom.ActivePage := tsAutoInc;
      edtGeneratorName.SetFocus;
      Exit;
    end;

    if FUseCase.CreateTable(FProfile, Struct, AutoInc, Msg) then
    begin
      FCreatedTableName := Struct.TableName;
      FCreatedGenerator := AutoInc.CreateGenerator and (AutoInc.GeneratorName <> '');
      FCreatedTrigger := AutoInc.CreateTrigger and (AutoInc.TriggerName <> '') and
        (AutoInc.PrimaryKeyColumn <> '') and (AutoInc.GeneratorName <> '');
      ModalResult := mrOk;
    end
    else if not IsDdlCancelledMessage(Msg) then
      MessageDlg('Erro ao criar tabela', Msg, mtError, [mbOK], 0);
  finally
    Struct.Free;
  end;
end;

end.
