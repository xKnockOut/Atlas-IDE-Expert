/// <summary>Prüfpunkt problems.forFile für den Selbsttest mit den Teilen der laufenden IDE.</summary>
/// <remarks>
/// Prüfpunkt problems.forFile für den Selbsttest (#3638) mit den Teilen der laufenden IDE: dem Problemspeicher des
/// Controllers und der Datei des oberen Editors. Die Quelle selbst (Atlas.IDE.Base.Adapters.SelfTestProblems) kennt
/// beide nur über Schnittstellen; ProvideBaseContracts meldet sie an.</remarks>
unit Atlas.IDE.Base.Shell.Adapters.SelfTest;

interface

uses
  Atlas.IDE.Base.Foundation.SelfTest;

/// <summary>Neue Quelle des Prüfpunkts problems.forFile.</summary>
function ProblemsSelfTestSource: IAtlasSelfTestSource;

implementation

uses
  Atlas.Plugin.Files.Contract,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Base.Adapters.SelfTestProblems,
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

end.
