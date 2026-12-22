unit Test.WorkspaceRepository;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry,
  Infrastructure.JsonWorkspaceRepository;

type
  TTestWorkspaceRepository = class(TTestCase)
  published
    procedure TestSaveAndLoadAllTabKindsAndTreeState;
    procedure TestLoadLegacySqlOnlyWorkspaceDefaultsToSqlKind;
  end;

implementation

procedure TTestWorkspaceRepository.TestSaveAndLoadAllTabKindsAndTreeState;
var
  TmpPath: string;
  Repo: TJsonWorkspaceRepository;
  State, Loaded: TWorkspaceState;
  Tab: TWorkspaceTabState;
begin
  TmpPath := IncludeTrailingPathDelimiter(GetTempDir(False)) +
    'multidb_workspace_test_' + IntToStr(GetTickCount64) + '.json';
  Repo := TJsonWorkspaceRepository.Create(TmpPath);
  State := TWorkspaceState.Create;
  Loaded := nil;
  try
    State.ActiveTabIndex := 2;
    State.WindowWidth := 1280;
    State.WindowHeight := 800;
    State.WindowMaximized := True;
    State.LeftPanelWidth := 310;
    State.LeftPanelVisible := True;
    State.FloatingWindowsMode := True;
    State.ActiveDatabaseProfileId := 'conn-1';
    State.HasTreeState := True;
    State.SelectedTreeNode := 'cat:conn-1:2';
    State.AddExpandedTreeNode('folder:Producao');
    State.AddExpandedTreeNode('conn:conn-1');
    State.AddExpandedTreeNode('cat:conn-1:2');

    Tab := Default(TWorkspaceTabState);
    Tab.Kind := wtkSql;
    Tab.Title := 'Consulta 1';
    Tab.ProfileId := 'conn-1';
    Tab.SqlText := 'SELECT * FROM CLIENTES';
    Tab.BatchSize := '250';
    Tab.MemoryLimit := '256 MB';
    Tab.AutoCommit := True;
    Tab.CaretX := 8;
    Tab.CaretY := 1;
    Tab.TopLine := 1;
    Tab.IsFloating := True;
    Tab.WinLeft := 40;
    Tab.WinTop := 30;
    Tab.WinWidth := 720;
    Tab.WinHeight := 510;
    Tab.WinMaximized := False;
    State.AddTab(Tab);

    Tab := Default(TWorkspaceTabState);
    Tab.Kind := wtkTable;
    Tab.Title := 'Tabela: CLIENTES';
    Tab.ProfileId := 'conn-1';
    Tab.ObjectName := 'CLIENTES';
    Tab.SubTabIndex := 3;
    State.AddTab(Tab);

    Tab := Default(TWorkspaceTabState);
    Tab.Kind := wtkObject;
    Tab.Title := 'Proc: SP_CALC';
    Tab.ProfileId := 'conn-1';
    Tab.ObjectKind := 2;
    Tab.ObjectName := 'SP_CALC';
    Tab.IsNewObject := False;
    Tab.IsDirty := True;
    Tab.SqlText := 'CREATE OR ALTER PROCEDURE SP_CALC AS BEGIN END';
    Tab.CaretX := 5;
    Tab.CaretY := 1;
    Tab.TopLine := 1;
    State.AddTab(Tab);

    Tab := Default(TWorkspaceTabState);
    Tab.Kind := wtkComparer;
    Tab.Title := 'Comparar Bases';
    Tab.ProfileId := 'conn-1';
    Tab.TargetProfileId := 'conn-2';
    State.AddTab(Tab);

    Tab := Default(TWorkspaceTabState);
    Tab.Kind := wtkScript;
    Tab.Title := 'Script 5';
    Tab.ProfileId := 'conn-2';
    Tab.SqlText := 'COMMIT;';
    Tab.CaretX := 3;
    Tab.CaretY := 1;
    Tab.TopLine := 1;
    State.AddTab(Tab);

    Repo.Save(State);
    Loaded := Repo.Load;

    AssertEquals(2, Loaded.ActiveTabIndex);
    AssertTrue(Loaded.FloatingWindowsMode);
    AssertEquals('conn-1', Loaded.ActiveDatabaseProfileId);
    AssertTrue(Loaded.HasTreeState);
    AssertEquals('cat:conn-1:2', Loaded.SelectedTreeNode);
    AssertEquals(3, Length(Loaded.ExpandedTreeNodes));
    AssertEquals('folder:Producao', Loaded.ExpandedTreeNodes[0]);
    AssertEquals('conn:conn-1', Loaded.ExpandedTreeNodes[1]);
    AssertEquals('cat:conn-1:2', Loaded.ExpandedTreeNodes[2]);

    AssertEquals(5, Length(Loaded.Tabs));
    AssertEquals(Ord(wtkSql), Ord(Loaded.Tabs[0].Kind));
    AssertEquals('SELECT * FROM CLIENTES', Loaded.Tabs[0].SqlText);
    AssertEquals(8, Loaded.Tabs[0].CaretX);
    AssertTrue(Loaded.Tabs[0].AutoCommit);
    AssertTrue(Loaded.Tabs[0].IsFloating);
    AssertEquals(40, Loaded.Tabs[0].WinLeft);
    AssertEquals(30, Loaded.Tabs[0].WinTop);
    AssertEquals(720, Loaded.Tabs[0].WinWidth);
    AssertEquals(510, Loaded.Tabs[0].WinHeight);
    AssertFalse(Loaded.Tabs[0].WinMaximized);

    AssertEquals(Ord(wtkTable), Ord(Loaded.Tabs[1].Kind));
    AssertEquals('CLIENTES', Loaded.Tabs[1].ObjectName);
    AssertEquals(3, Loaded.Tabs[1].SubTabIndex);

    AssertEquals(Ord(wtkObject), Ord(Loaded.Tabs[2].Kind));
    AssertEquals('SP_CALC', Loaded.Tabs[2].ObjectName);
    AssertTrue(Loaded.Tabs[2].IsDirty);
    AssertEquals('CREATE OR ALTER PROCEDURE SP_CALC AS BEGIN END', Loaded.Tabs[2].SqlText);

    AssertEquals(Ord(wtkComparer), Ord(Loaded.Tabs[3].Kind));
    AssertEquals('conn-1', Loaded.Tabs[3].ProfileId);
    AssertEquals('conn-2', Loaded.Tabs[3].TargetProfileId);

    AssertEquals(Ord(wtkScript), Ord(Loaded.Tabs[4].Kind));
    AssertEquals('COMMIT;', Loaded.Tabs[4].SqlText);
  finally
    Loaded.Free;
    State.Free;
    Repo.Free;
    if FileExists(TmpPath) then
      DeleteFile(TmpPath);
  end;
end;

procedure TTestWorkspaceRepository.TestLoadLegacySqlOnlyWorkspaceDefaultsToSqlKind;
var
  TmpPath: string;
  SL: TStringList;
  Repo: TJsonWorkspaceRepository;
  Loaded: TWorkspaceState;
begin
  TmpPath := IncludeTrailingPathDelimiter(GetTempDir(False)) +
    'multidb_workspace_legacy_' + IntToStr(GetTickCount64) + '.json';
  SL := TStringList.Create;
  Repo := TJsonWorkspaceRepository.Create(TmpPath);
  Loaded := nil;
  try
    SL.Text :=
      '{' + LineEnding +
      '  "activeTabIndex": 0,' + LineEnding +
      '  "tabs": [' + LineEnding +
      '    { "title": "SQL 1", "profileId": "p1", "sql": "SELECT 1", "batchSize": "100", "memoryLimit": "128 MB", "autoCommit": false }' + LineEnding +
      '  ]' + LineEnding +
      '}';
    SL.SaveToFile(TmpPath, TEncoding.UTF8);

    Loaded := Repo.Load;
    AssertFalse(Loaded.FloatingWindowsMode);
    AssertEquals('', Loaded.ActiveDatabaseProfileId);
    AssertFalse(Loaded.HasTreeState);
    AssertEquals(0, Length(Loaded.ExpandedTreeNodes));
    AssertEquals(1, Length(Loaded.Tabs));
    AssertEquals(Ord(wtkSql), Ord(Loaded.Tabs[0].Kind));
    AssertEquals('SQL 1', Loaded.Tabs[0].Title);
    AssertEquals('SELECT 1', Loaded.Tabs[0].SqlText);
    AssertFalse(Loaded.Tabs[0].IsFloating);
  finally
    Loaded.Free;
    Repo.Free;
    SL.Free;
    if FileExists(TmpPath) then
      DeleteFile(TmpPath);
  end;
end;

initialization
  RegisterTest(TTestWorkspaceRepository);

end.
