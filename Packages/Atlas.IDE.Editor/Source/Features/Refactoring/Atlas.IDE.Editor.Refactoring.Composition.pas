/// <summary>Komposition der Refactorings: baut die Dienste aus Hosting und Base zusammen.</summary>
/// <remarks>Die Dienste von Base reicht die Komposition des Moduls herein (#3093). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Composition;

interface

uses
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Editor.Refactoring.Contract;

type
  TAtlasRefactoringComposition = record
  public
    /// <summary>Dienste für die Befehle und die Methodenreihenfolge; ACodeEdits, AShowResults und APreview dürfen
    /// fehlen.</summary>
    class function Services(const ACodeEdits: IAtlasCodeEdits; const AShowResults: TAtlasRefactoringShowResults;
      const APreview: TAtlasRefactoringPreview): TAtlasRefactoringServices; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Refactoring.Hosting.Dialogs,
  Atlas.IDE.Editor.Refactoring.Hosting.Projects,
  Atlas.IDE.Editor.Refactoring.Hosting.Editor;

{ TAtlasRefactoringComposition }

class function TAtlasRefactoringComposition.Services(const ACodeEdits: IAtlasCodeEdits;
  const AShowResults: TAtlasRefactoringShowResults; const APreview: TAtlasRefactoringPreview):
  TAtlasRefactoringServices;
begin
  Result := Default(TAtlasRefactoringServices);
  Result.CodeEdits := ACodeEdits;
  Result.Dialogs := TAtlasRefactoringDialogsHost.New;
  Result.Projects := TAtlasRefactoringProjectsHost.New;
  Result.Editor := TAtlasRefactoringEditorHost.New;
  Result.NewTimer := TAtlasRefactoringEditorHost.Timers();
  Result.ShowResults := AShowResults;
  Result.Preview := APreview;
  Result.ShowMessages :=
    procedure
    begin
      TAtlasRefactoringEditorHost.ShowMessages;
    end;
end;

end.
