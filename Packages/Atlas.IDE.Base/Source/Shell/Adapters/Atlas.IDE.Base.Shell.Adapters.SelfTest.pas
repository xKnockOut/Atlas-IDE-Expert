/// <summary>Prüfpunkte problems.forFile und window.rows für den Selbsttest mit den Teilen der laufenden
/// IDE.</summary>
/// <remarks>
/// Prüfpunkt problems.forFile für den Selbsttest (#3638) mit den Teilen der laufenden IDE: dem Problemspeicher des
/// Controllers und der Datei des oberen Editors. Die Quelle selbst (Atlas.IDE.Base.Adapters.SelfTestProblems) kennt
/// beide nur über Schnittstellen; ProvideBaseContracts meldet sie an. Ebenso window.rows (#4381): Die Zeilen zählt
/// TAtlasRowCount im sichtbaren Dockfenster (TAtlasIdeDockWindows.ShownFrame).</remarks>
unit Atlas.IDE.Base.Shell.Adapters.SelfTest;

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
  Atlas.IDE.Base.Shell.Adapters.Workbench;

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
