unit Infrastructure.JsonWorkspaceRepository;

{$mode objfpc}{$H+}

interface

uses
  Classes,
  SysUtils,
  Generics.Collections,
  fpjson,
  jsonparser,
  Domain.AppLogger;

type
  TWorkspaceTabKind = (
    wtkSql,
    wtkTable,
    wtkObject,
    wtkMonitor,
    wtkComparer,
    wtkScript
  );

  TWorkspaceTabState = record
    Kind: TWorkspaceTabKind;
    Title: string;
    ProfileId: string;
    SqlText: string;
    BatchSize: string;
    MemoryLimit: string;
    AutoCommit: Boolean;
    ObjectKind: Integer;
    ObjectName: string;
    IsNewObject: Boolean;
    IsDirty: Boolean;
    SubTabIndex: Integer;
    TargetProfileId: string;
    CaretX: Integer;
    CaretY: Integer;
    TopLine: Integer;
    IsFloating: Boolean;
    WinLeft: Integer;
    WinTop: Integer;
    WinWidth: Integer;
    WinHeight: Integer;
    WinMaximized: Boolean;
  end;

  TWorkspaceState = class
  public
    ActiveTabIndex: Integer;
    WindowWidth: Integer;
    WindowHeight: Integer;
    WindowMaximized: Boolean;
    LeftPanelWidth: Integer;
    LeftPanelVisible: Boolean;
    FloatingWindowsMode: Boolean;
    ActiveDatabaseProfileId: string;
    HasTreeState: Boolean;
    SelectedTreeNode: string;
    ExpandedTreeNodes: array of string;
    Tabs: array of TWorkspaceTabState;
    constructor Create;
    procedure AddTab(const ATab: TWorkspaceTabState);
    procedure AddExpandedTreeNode(const ANodeKey: string);
  end;

  { Salva e restaura abas abertas e estado da árvore em workspace.json }
  TJsonWorkspaceRepository = class
  private
    FFilePath: string;
  public
    constructor Create(const AFilePath: string = '');
    function Load: TWorkspaceState;
    procedure Save(const AState: TWorkspaceState);
  end;

function WorkspaceTabKindToStr(const AKind: TWorkspaceTabKind): string;
function StrToWorkspaceTabKind(const AStr: string): TWorkspaceTabKind;

implementation

function WorkspaceTabKindToStr(const AKind: TWorkspaceTabKind): string;
begin
  case AKind of
    wtkSql: Result := 'sql';
    wtkTable: Result := 'table';
    wtkObject: Result := 'object';
    wtkMonitor: Result := 'monitor';
    wtkComparer: Result := 'comparer';
    wtkScript: Result := 'script';
  else
    Result := 'sql';
  end;
end;

function StrToWorkspaceTabKind(const AStr: string): TWorkspaceTabKind;
var
  S: string;
begin
  S := LowerCase(Trim(AStr));
  if S = 'table' then
    Result := wtkTable
  else if S = 'object' then
    Result := wtkObject
  else if S = 'monitor' then
    Result := wtkMonitor
  else if S = 'comparer' then
    Result := wtkComparer
  else if S = 'script' then
    Result := wtkScript
  else
    Result := wtkSql;
end;

constructor TWorkspaceState.Create;
begin
  inherited Create;
  ActiveTabIndex := 0;
  WindowWidth := 0;
  WindowHeight := 0;
  WindowMaximized := False;
  LeftPanelWidth := 0;
  LeftPanelVisible := True;
  HasTreeState := False;
  SelectedTreeNode := '';
  SetLength(ExpandedTreeNodes, 0);
  SetLength(Tabs, 0);
end;

procedure TWorkspaceState.AddTab(const ATab: TWorkspaceTabState);
var
  Idx: Integer;
begin
  Idx := Length(Tabs);
  SetLength(Tabs, Idx + 1);
  Tabs[Idx] := ATab;
end;

procedure TWorkspaceState.AddExpandedTreeNode(const ANodeKey: string);
var
  Idx: Integer;
  CleanKey: string;
begin
  CleanKey := Trim(ANodeKey);
  if CleanKey = '' then
    Exit;
  Idx := Length(ExpandedTreeNodes);
  SetLength(ExpandedTreeNodes, Idx + 1);
  ExpandedTreeNodes[Idx] := CleanKey;
end;

constructor TJsonWorkspaceRepository.Create(const AFilePath: string);
begin
  inherited Create;
  if Trim(AFilePath) <> '' then
    FFilePath := AFilePath
  else
    FFilePath := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) + 'workspace.json';
end;

function TJsonWorkspaceRepository.Load: TWorkspaceState;
var
  SL: TStringList;
  Data: TJSONData;
  Root, TabObj: TJSONObject;
  Arr: TJSONArray;
  I: Integer;
  Tab: TWorkspaceTabState;
begin
  Result := TWorkspaceState.Create;
  if not FileExists(FFilePath) then
    Exit;

  SL := TStringList.Create;
  try
    try
      SL.LoadFromFile(FFilePath, TEncoding.UTF8);
      if Trim(SL.Text) = '' then
        Exit;

      Data := GetJSON(SL.Text);
      try
        if not (Data is TJSONObject) then
          Exit;
        Root := TJSONObject(Data);
        Result.ActiveTabIndex := Root.Get('activeTabIndex', 0);
        Result.WindowWidth := Root.Get('windowWidth', 0);
        Result.WindowHeight := Root.Get('windowHeight', 0);
        Result.WindowMaximized := Root.Get('windowMaximized', False);
        Result.LeftPanelWidth := Root.Get('leftPanelWidth', 0);
        Result.LeftPanelVisible := Root.Get('leftPanelVisible', True);
        Result.FloatingWindowsMode := Root.Get('floatingWindowsMode', False);
        Result.ActiveDatabaseProfileId := Root.Get('activeDatabaseProfileId', '');
        Result.HasTreeState := Root.Get('hasTreeState', False);
        Result.SelectedTreeNode := Root.Get('selectedTreeNode', '');

        Arr := Root.Get('expandedTreeNodes', TJSONArray(nil));
        if Arr <> nil then
        begin
          for I := 0 to Arr.Count - 1 do
            Result.AddExpandedTreeNode(Arr.Strings[I]);
        end;

        Arr := Root.Get('tabs', TJSONArray(nil));
        if Arr <> nil then
        begin
          for I := 0 to Arr.Count - 1 do
          begin
            if Arr.Items[I] is TJSONObject then
            begin
              TabObj := TJSONObject(Arr.Items[I]);
              Tab := Default(TWorkspaceTabState);
              Tab.Kind := StrToWorkspaceTabKind(TabObj.Get('kind', 'sql'));
              Tab.Title := TabObj.Get('title', '');
              Tab.ProfileId := TabObj.Get('profileId', '');
              Tab.SqlText := TabObj.Get('sql', '');
              Tab.BatchSize := TabObj.Get('batchSize', '100');
              Tab.MemoryLimit := TabObj.Get('memoryLimit', '128 MB');
              Tab.AutoCommit := TabObj.Get('autoCommit', False);
              Tab.ObjectKind := TabObj.Get('objectKind', 0);
              Tab.ObjectName := TabObj.Get('objectName', '');
              Tab.IsNewObject := TabObj.Get('isNewObject', False);
              Tab.IsDirty := TabObj.Get('isDirty', False);
              Tab.SubTabIndex := TabObj.Get('subTabIndex', 0);
              Tab.TargetProfileId := TabObj.Get('targetProfileId', '');
              Tab.CaretX := TabObj.Get('caretX', 1);
              Tab.CaretY := TabObj.Get('caretY', 1);
              Tab.TopLine := TabObj.Get('topLine', 1);
              Tab.IsFloating := TabObj.Get('isFloating', False);
              Tab.WinLeft := TabObj.Get('winLeft', 0);
              Tab.WinTop := TabObj.Get('winTop', 0);
              Tab.WinWidth := TabObj.Get('winWidth', 0);
              Tab.WinHeight := TabObj.Get('winHeight', 0);
              Tab.WinMaximized := TabObj.Get('winMaximized', False);
              Result.AddTab(Tab);
            end;
          end;
        end;
      finally
        Data.Free;
      end;
    except
      on E: Exception do
        LogException('JsonWorkspaceRepository.Load', E);
    end;
  finally
    SL.Free;
  end;
end;

procedure TJsonWorkspaceRepository.Save(const AState: TWorkspaceState);
var
  Root, TabObj: TJSONObject;
  Arr: TJSONArray;
  I: Integer;
  SL: TStringList;
  Dir: string;
begin
  if AState = nil then
    Exit;

  Dir := ExtractFileDir(FFilePath);
  if (Dir <> '') and (not DirectoryExists(Dir)) then
    ForceDirectories(Dir);

  Root := TJSONObject.Create;
  try
    Root.Add('activeTabIndex', AState.ActiveTabIndex);
    Root.Add('windowWidth', AState.WindowWidth);
    Root.Add('windowHeight', AState.WindowHeight);
    Root.Add('windowMaximized', AState.WindowMaximized);
    Root.Add('leftPanelWidth', AState.LeftPanelWidth);
    Root.Add('leftPanelVisible', AState.LeftPanelVisible);
    Root.Add('floatingWindowsMode', AState.FloatingWindowsMode);
    Root.Add('activeDatabaseProfileId', AState.ActiveDatabaseProfileId);
    Root.Add('hasTreeState', AState.HasTreeState);
    Root.Add('selectedTreeNode', AState.SelectedTreeNode);

    Arr := TJSONArray.Create;
    for I := 0 to High(AState.ExpandedTreeNodes) do
      Arr.Add(AState.ExpandedTreeNodes[I]);
    Root.Add('expandedTreeNodes', Arr);

    Arr := TJSONArray.Create;
    for I := 0 to High(AState.Tabs) do
    begin
      TabObj := TJSONObject.Create;
      TabObj.Add('kind', WorkspaceTabKindToStr(AState.Tabs[I].Kind));
      TabObj.Add('title', AState.Tabs[I].Title);
      TabObj.Add('profileId', AState.Tabs[I].ProfileId);
      TabObj.Add('sql', AState.Tabs[I].SqlText);
      TabObj.Add('batchSize', AState.Tabs[I].BatchSize);
      TabObj.Add('memoryLimit', AState.Tabs[I].MemoryLimit);
      TabObj.Add('autoCommit', AState.Tabs[I].AutoCommit);
      TabObj.Add('objectKind', AState.Tabs[I].ObjectKind);
      TabObj.Add('objectName', AState.Tabs[I].ObjectName);
      TabObj.Add('isNewObject', AState.Tabs[I].IsNewObject);
      TabObj.Add('isDirty', AState.Tabs[I].IsDirty);
      TabObj.Add('subTabIndex', AState.Tabs[I].SubTabIndex);
      TabObj.Add('targetProfileId', AState.Tabs[I].TargetProfileId);
      TabObj.Add('caretX', AState.Tabs[I].CaretX);
      TabObj.Add('caretY', AState.Tabs[I].CaretY);
      TabObj.Add('topLine', AState.Tabs[I].TopLine);
      TabObj.Add('isFloating', AState.Tabs[I].IsFloating);
      TabObj.Add('winLeft', AState.Tabs[I].WinLeft);
      TabObj.Add('winTop', AState.Tabs[I].WinTop);
      TabObj.Add('winWidth', AState.Tabs[I].WinWidth);
      TabObj.Add('winHeight', AState.Tabs[I].WinHeight);
      TabObj.Add('winMaximized', AState.Tabs[I].WinMaximized);
      Arr.Add(TabObj);
    end;
    Root.Add('tabs', Arr);

    SL := TStringList.Create;
    try
      SL.Text := Root.FormatJSON;
      SL.SaveToFile(FFilePath, TEncoding.UTF8);
    finally
      SL.Free;
    end;
  finally
    Root.Free;
  end;
end;

end.
