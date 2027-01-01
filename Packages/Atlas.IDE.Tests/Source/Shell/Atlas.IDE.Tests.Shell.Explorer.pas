/// <summary>Fenster „Atlas-Tests“ als Eintrag der Aktivitätsleisten und die Testlisten als Befehle und Taste.</summary>
/// <remarks>
/// Fenster und Testlisten gehören dem Feature Testing; hier stehen nur die Beiträge zu Base:
/// - das Fenster als Eintrag „Tests“ der Aktivitätsleisten (#3055),
/// - je Testliste ein Befehl „Testliste ausführen: &lt;Name&gt;“ (#2167) und die Taste tests.lists.runKey für die
///   zuletzt benutzte.</remarks>
unit Atlas.IDE.Tests.Shell.Explorer;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.ActivityBar,
  Atlas.IDE.Tests.Testing.Contract.Explorer,
  Atlas.IDE.Tests.Testing.Contract.Service;

/// <summary>Fenster AWindow („Atlas-Tests“) als Eintrag der Aktivitätsleisten (#3055); ACommands öffnet es.</summary>
function ExplorerActivityItem(const ACommands: IAtlasTestsCommands;
  const AWindow: IAtlasTestsExplorerWindow): IAtlasActivityItem;
/// <summary>Je Testliste aus ALists ein Befehl der Palette.</summary>
function ListCommands(const ALists: IAtlasTestsLists): TArray<TAtlasModuleCommand>;
/// <summary>Taste für die zuletzt benutzte Testliste aus ALists; leer ohne tests.lists oder ohne Taste.</summary>
function ListKeys(const ALists: IAtlasTestsLists): TArray<TAtlasModuleKey>;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Core.Modules.ActivityItem,
  Atlas.IDE.Tests.Shell.Texts;

/// <summary>Fenster „Atlas-Tests“ über ACommands öffnen.</summary>
function ShowOf(const ACommands: IAtlasTestsCommands): TProc;
begin
  Result :=
    procedure
    begin
      ACommands.Execute(TAtlasTestsAction.ShowExplorer);
    end;
end;

/// <summary>Ist AWindow zu sehen?</summary>
function ShownOf(const AWindow: IAtlasTestsExplorerWindow): TFunc<Boolean>;
begin
  Result :=
    function: Boolean
    begin
      Result := AWindow.Visible;
    end;
end;

/// <summary>AWindow ausblenden.</summary>
function HideOf(const AWindow: IAtlasTestsExplorerWindow): TProc;
begin
  Result :=
    procedure
    begin
      AWindow.Hide;
    end;
end;

/// <summary>AWindow auf der Seite einer Aktivitätsleiste andocken.</summary>
function DockOf(const AWindow: IAtlasTestsExplorerWindow): TProc<TAtlasActivitySide>;
begin
  Result :=
    procedure(ASide: TAtlasActivitySide)
    begin
      AWindow.DockTo(ASide);
    end;
end;

function ExplorerActivityItem(const ACommands: IAtlasTestsCommands;
  const AWindow: IAtlasTestsExplorerWindow): IAtlasActivityItem;
const
  cId = 'atlas.tests';
  /// <summary>Codepunkt „Prüfliste“ in Segoe Fluent Icons / MDL2 Assets.</summary>
  cGlyph = $E9D5;
  /// <summary>Linke Leiste zwischen „Ausführen und Debuggen“ und „Atlas-Prüfung“.</summary>
  cOrder = 55;
var
  mParts: TAtlasActivityItemParts;
begin
  mParts := Default(TAtlasActivityItemParts);
  mParts.Info := TAtlasActivityItem.NewInfo(cId, TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.ActivityTests),
    cGlyph, TAtlasActivitySide.Left, cOrder);
  mParts.IsShown := ShownOf(AWindow);
  mParts.Show := ShowOf(ACommands);
  mParts.Hide := HideOf(AWindow);
  mParts.DockTo := DockOf(AWindow);
  Result := TAtlasActivityItem.Create(mParts);
end;

{ Testlisten (#2167) }

/// <summary>Befehl „Testliste ausführen: AName“; eigene Routine, damit jeder Befehl seinen Namen fängt.</summary>
function ListCommand(const ALists: IAtlasTestsLists; const AName: string): TAtlasModuleCommand;
begin
  Result := Default(TAtlasModuleCommand);
  Result.Id := 'Atlas.RunTestList:' + AName;
  Result.Caption := TAtlasTestsShellTexts.Fmt(TAtlasTestsShellTextId.ListsRunCommand, [AName]);
  Result.Description := TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.ListsRunCommandHint);
  Result.Run :=
    procedure
    begin
      ALists.Run(AName);
    end;
end;

function ListCommands(const ALists: IAtlasTestsLists): TArray<TAtlasModuleCommand>;
var
  mName: string;
begin
  Result := nil;
  for mName in ALists.Names do
  begin
    Result := Result + [ListCommand(ALists, mName)];
  end;
end;

/// <summary>Zuletzt benutzte Testliste ausführen; False ohne eine (die Taste geht dann an die IDE).</summary>
function RunLastOf(const ALists: IAtlasTestsLists): TFunc<Boolean>;
begin
  Result :=
    function: Boolean
    begin
      Result := ALists.RunLast;
    end;
end;

function ListKeys(const ALists: IAtlasTestsLists): TArray<TAtlasModuleKey>;
var
  mKey: TAtlasModuleKey;
begin
  Result := nil;
  // Zuletzt benutzte Testliste (#2167): ohne Liste geht die Taste an die IDE weiter.
  if not ALists.Wanted or (TAtlasSettings.Current.TestsListsRunKey = 0) then
  begin
    Exit;
  end;
  mKey := Default(TAtlasModuleKey);
  mKey.Id := 'Atlas.RunLastTestList';
  mKey.Caption := TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.ListsRunLast);
  mKey.Key := TAtlasSettings.Current.TestsListsRunKey;
  mKey.Attempt := RunLastOf(ALists);
  Result := [mKey];
end;

end.
