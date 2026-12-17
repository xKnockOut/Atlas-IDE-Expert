/// <summary>Dienste der Refactorings beim Start des Moduls: Code-Änderungen, Ergebnisfenster und Vorschau.</summary>
/// <remarks>
/// Dienste der Refactorings (#3093) beim Start des Moduls: Code-Änderungen aus der Registry, Ergebnisfenster und
/// Vorschau von Base als Methodenreferenzen; Fenster, Projekte und Editor setzt
/// Atlas.IDE.Editor.Refactoring.Composition aus dem Hosting des Features. Composition.Start ruft Start und Stop. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Editor.Shell.Composition.Refactoring;

interface

/// <summary>Dienste der Refactorings setzen.</summary>
procedure StartRefactoringServices;
/// <summary>Dienste der Refactorings leeren.</summary>
procedure StopRefactoringServices;

implementation

uses
  Atlas.Plugin.Results.Model,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Platform.Results.Window,
  Atlas.IDE.Base.Platform.Results.View,
  Atlas.IDE.Base.Platform.Results.RenamePreview,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Editor.Refactoring.Contract,
  Atlas.IDE.Editor.Refactoring.Composition;

/// <summary>Stellen der Refactorings als Einträge des Ergebnisfensters.</summary>
function ResultEntries(const AEntries: TArray<TAtlasRefactoringEntry>): TArray<TAtlasResultEntry>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AEntries));
  for mIndex := 0 to High(AEntries) do
  begin
    Result[mIndex] := TAtlasResultEntry.Create(AEntries[mIndex].FileName, AEntries[mIndex].Line,
      AEntries[mIndex].Character);
    Result[mIndex].Text := AEntries[mIndex].Text;
  end;
end;

/// <summary>Einträge der Refactorings im Ergebnisfenster.</summary>
procedure ShowRefactoringResults(const ATitle: string; const AEntries: TArray<TAtlasRefactoringEntry>);
begin
  TAtlasIdeResultsWindow.ShowEntries(ATitle, ResultEntries(AEntries));
end;

/// <summary>Vorschau der Refactorings wie beim Umbenennen; Doppelklick zeigt die Stelle.</summary>
function PreviewRefactoring(const ATitle, AHint, AApply: string;
  const AEntries: TArray<TAtlasRefactoringEntry>): Boolean;
var
  mOpen: TAtlasResultsOpen;
begin
  mOpen :=
    procedure(const AFileName: string; ALine, ACharacter: Integer)
    begin
      TAtlasIdeNavigation.GoToLocation(AFileName, ALine, ACharacter);
    end;
  Result := TAtlasRenamePreview.Execute(ATitle, AHint, AApply, TAtlasResults.Group(ResultEntries(AEntries)), mOpen);
end;

procedure StartRefactoringServices;
var
  mItem: IInterface;
  mCodeEdits: IAtlasCodeEdits;
begin
  mCodeEdits := nil;
  for mItem in AtlasModuleRegistry.FindAll(IAtlasCodeEdits) do
  begin
    mCodeEdits := mItem as IAtlasCodeEdits;
  end;
  TAtlasRefactoringComposition.Start(mCodeEdits, ShowRefactoringResults, PreviewRefactoring);
end;

procedure StopRefactoringServices;
begin
  TAtlasRefactoringComposition.Stop;
end;

end.
