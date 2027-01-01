/// <summary>Refactorings mit ihren Diensten: Code-Änderungen, Ergebnisfenster und Vorschau.</summary>
/// <remarks>
/// Dienste der Refactorings (#3093): Code-Änderungen aus der Registry, Ergebnisfenster und Vorschau von Base als
/// Methodenreferenzen; Fenster, Projekte und Editor setzt Atlas.IDE.Editor.Refactoring.Composition aus dem Hosting
/// des Features. Wer die Befehle oder die Methodenreihenfolge erzeugt, gibt ihnen das Ergebnis mit. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Editor.Shell.Composition.Refactoring;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Refactoring.Contract,
  Atlas.IDE.Editor.Refactoring.Contract.Commands;

/// <summary>Dienste der Refactorings nach dem heutigen Stand der Registry.</summary>
function EditorRefactoringServices: TAtlasRefactoringServices;
/// <summary>Umbauten mit diesen Diensten, der Sitzung von Base und dem Platzhalter-Modus; ASay: Zeile für die
/// Meldungsansicht.</summary>
function EditorRefactorings(const ASay: TProc<string>): IAtlasRefactoringCommands;

implementation

uses
  Atlas.Plugin.Results.Model,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.ToolsApi.Results.Window,
  Atlas.Vcl.Results.View,
  Atlas.Vcl.Results.RenamePreview,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Editor.Refactoring.Composition,
  Atlas.IDE.Editor.Refactoring.Providers.Commands,
  Atlas.IDE.Editor.Shell.Composition.Placeholders;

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

function EditorRefactoringServices: TAtlasRefactoringServices;
var
  mItem: IInterface;
  mCodeEdits: IAtlasCodeEdits;
begin
  mCodeEdits := nil;
  for mItem in AtlasModuleRegistry.FindAll(IAtlasCodeEdits) do
  begin
    mCodeEdits := mItem as IAtlasCodeEdits;
  end;
  Result := TAtlasRefactoringComposition.Services(mCodeEdits, ShowRefactoringResults, PreviewRefactoring);
end;

function EditorRefactorings(const ASay: TProc<string>): IAtlasRefactoringCommands;
var
  mHost: TAtlasRefactoringCommandsHost;
begin
  mHost := Default(TAtlasRefactoringCommandsHost);
  mHost.Services := EditorRefactoringServices;
  mHost.Session := TAtlasIdeHost.ActiveSession;
  mHost.Say := ASay;
  mHost.Placeholders := StartPlaceholdersInView;
  Result := TAtlasRefactoringCommands.Create(mHost);
end;

end.
