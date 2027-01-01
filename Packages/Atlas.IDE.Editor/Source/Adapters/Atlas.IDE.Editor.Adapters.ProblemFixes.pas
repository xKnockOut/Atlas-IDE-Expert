/// <summary>Code-Aktionen an einem Befund als IAtlasProblemFixes für das Fenster „Atlas-Prüfung“.</summary>
/// <remarks>
/// Code-Aktionen an einem Befund als IAtlasProblemFixes für das Fenster „Atlas-Prüfung“ in Base (#909, #2935). Die
/// Shell reicht das Anwenden (TAtlasCodeActionCommands.ApplyTagged) als Methodenreferenz herein und meldet den Adapter
/// an und ab. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Adapters.ProblemFixes;

interface

uses
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Problems.Contract,
  Atlas.IDE.Base.Foundation.Problems;

type
  TAtlasApplyTaggedProc = reference to procedure(const ARange: TLspRange; const ATag: string);

  TAtlasProblemFixesAdapter = class(TInterfacedObject, IAtlasProblemFixes)
  private
    FApply: TAtlasApplyTaggedProc;
  public
    /// <summary>Adapter über AApply, das die Aktion mit Marke an einer Stelle ausführt.</summary>
    constructor Create(const AApply: TAtlasApplyTaggedProc);
    /// <inheritdoc/>
    procedure ApplyTagged(const AProblem: TAtlasProblem; const ATag: string);
  end;

implementation

constructor TAtlasProblemFixesAdapter.Create(const AApply: TAtlasApplyTaggedProc);
begin
  inherited Create;
  FApply := AApply;
end;

procedure TAtlasProblemFixesAdapter.ApplyTagged(const AProblem: TAtlasProblem; const ATag: string);
begin
  FApply(TLspRange.Create(AProblem.StartLine, AProblem.StartCharacter, AProblem.EndLine, AProblem.EndCharacter),
    ATag);
end;

end.
