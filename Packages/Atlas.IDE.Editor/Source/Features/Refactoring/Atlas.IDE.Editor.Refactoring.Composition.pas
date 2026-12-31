/// <summary>Komposition der Refactorings: setzt die Dienste aus Hosting und Base und leert sie beim Abmelden.</summary>
/// <remarks>Die Dienste von Base reicht die Komposition des Moduls herein (#3093). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Composition;

interface

uses
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Editor.Refactoring.Contract;

type
  TAtlasRefactoringComposition = record
  public
    /// <summary>Dienste setzen; ACodeEdits, AShowResults und APreview dürfen fehlen.</summary>
    class procedure Start(const ACodeEdits: IAtlasCodeEdits; const AShowResults: TAtlasRefactoringShowResults;
      const APreview: TAtlasRefactoringPreview); static;
    /// <summary>Dienste leeren.</summary>
    class procedure Stop; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Refactoring.Providers.Services,
  Atlas.IDE.Editor.Refactoring.Hosting.Dialogs,
  Atlas.IDE.Editor.Refactoring.Hosting.Projects,
  Atlas.IDE.Editor.Refactoring.Hosting.Editor;

/// <summary>AServices an die Abläufe geben; Default leert sie.</summary>
procedure UseServices(const AServices: TAtlasRefactoringServices);
var
  mAccess: IAtlasRefactoringServiceAccess;
begin
  mAccess := TAtlasRefactoringServiceAccess.Create;
  mAccess.Use(AServices);
end;

{ TAtlasRefactoringComposition }

class procedure TAtlasRefactoringComposition.Start(const ACodeEdits: IAtlasCodeEdits;
  const AShowResults: TAtlasRefactoringShowResults; const APreview: TAtlasRefactoringPreview);
var
  mServices: TAtlasRefactoringServices;
begin
  mServices := Default(TAtlasRefactoringServices);
  mServices.CodeEdits := ACodeEdits;
  mServices.Dialogs := TAtlasRefactoringDialogsHost.New;
  mServices.Projects := TAtlasRefactoringProjectsHost.New;
  mServices.Editor := TAtlasRefactoringEditorHost.New;
  mServices.NewTimer := TAtlasRefactoringEditorHost.Timers();
  mServices.ShowResults := AShowResults;
  mServices.Preview := APreview;
  mServices.ShowMessages :=
    procedure
    begin
      TAtlasRefactoringEditorHost.ShowMessages;
    end;
  UseServices(mServices);
end;

class procedure TAtlasRefactoringComposition.Stop;
begin
  UseServices(Default(TAtlasRefactoringServices));
end;

end.
