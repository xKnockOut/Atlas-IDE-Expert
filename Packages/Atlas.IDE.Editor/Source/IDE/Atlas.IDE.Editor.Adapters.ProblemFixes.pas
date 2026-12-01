unit Atlas.IDE.Editor.Adapters.ProblemFixes;

// Code-Aktionen an einem Befund (TAtlasIdeEditorCommands.ApplyTagged) als IAtlasProblemFixes für das Fenster
// „Atlas-Prüfung“ in Base (#909, #2935). Composition.EditorDrawing meldet sie an und ab. Nur im Hauptthread.

interface

uses
  Atlas.Plugin.Problems.Contract,
  Atlas.IDE.Base.Foundation.Problems;

type
  TAtlasProblemFixesAdapter = class(TInterfacedObject, IAtlasProblemFixes)
  public
    procedure ApplyTagged(const AProblem: TAtlasProblem; const ATag: string);
  end;

implementation

uses
  Atlas.Plugin.Lsp.TextChanges,
  Atlas.IDE.Editor.Commands.Editor;

procedure TAtlasProblemFixesAdapter.ApplyTagged(const AProblem: TAtlasProblem; const ATag: string);
begin
  TAtlasIdeEditorCommands.ApplyTagged(TLspRange.Create(AProblem.StartLine, AProblem.StartCharacter,
    AProblem.EndLine, AProblem.EndCharacter), ATag);
end;

end.
