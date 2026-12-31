/// <summary>Prüfpunkte problems.forFile (#3638) und window.rows (#4381) für den Selbsttest mit den Teilen der
/// laufenden IDE.</summary>
/// <remarks>Für problems.forFile sind das der Problemspeicher des Controllers und die Datei des oberen Editors. Die
/// Quelle selbst (Atlas.IDE.Base.Adapters.SelfTestProblems) kennt beide nur über Schnittstellen;
/// ProvideSelfTestContracts (Atlas.IDE.Base.Shell.Composition.SelfTestContracts) meldet sie an. Die Zeilen für
/// window.rows zählt TAtlasRowCount im sichtbaren Dockfenster (TAtlasIdeDockWindows.ShownFrame).</remarks>
unit Atlas.IDE.Base.Shell.Composition.SelfTestSources;

interface

uses
  Atlas.IDE.Base.Foundation.SelfTest;

/// <summary>Neue Quelle des Prüfpunkts problems.forFile.</summary>
function ProblemsSelfTestSource: IAtlasSelfTestSource;
/// <summary>Neue Quelle des Prüfpunkts window.rows.</summary>
function WindowsSelfTestSource: IAtlasSelfTestSource;

implementation

uses
  Atlas.Plugin.Files.Contract,
  Atlas.ToolsApi.Windows.DockWindow,
  Atlas.Vcl.Controls.RowCount,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Base.Adapters.SelfTestProblems,
  Atlas.IDE.Base.Adapters.SelfTestWindows,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Adapters.Workbench;

/// <summary>Datei des oberen Editors; '' ohne Editor.</summary>
function TopEditorFile: string;
var
  mEditor: IAtlasActiveEditor;
begin
  Result := '';
  mEditor := TAtlasIdeHost.ActiveEditor;
  if mEditor <> nil then
  begin
    Result := mEditor.Caret.FileName;
  end;
end;

function ProblemsSelfTestSource: IAtlasSelfTestSource;
var
  mStore: IAtlasProblemStore;
begin
  mStore := TAtlasIdeProblemStore.Create;
  Result := TAtlasSelfTestProblems.Create(mStore, TopEditorFile);
end;

function WindowsSelfTestSource: IAtlasSelfTestSource;
begin
  Result := TAtlasSelfTestWindows.Create(
    function(const AWindow: string; out ARows: Integer): Boolean
    begin
      Result := TAtlasRowCount.Largest(TAtlasIdeDockWindows.ShownFrame(AWindow), ARows);
    end);
end;

end.
