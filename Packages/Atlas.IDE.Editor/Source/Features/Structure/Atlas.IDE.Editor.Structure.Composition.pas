/// <summary>Setzt das Feature Struktur zusammen: mitlaufender Kopf (#506), Paarfarben und Blocklinien (#514).</summary>
/// <remarks>
/// HeaderSource reicht den Kopf dem Adapter IAtlasStickyHeader des Moduls für den CodeInsight-Manager (#2935), damit
/// Tooltip und Gehe zu Definition der IDE ihn in der Ansicht von Code Insight fragen. Paarfarben und Blocklinien
/// startet und stoppt die Feature-Tabelle des Moduls. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Structure.Composition;

interface

uses
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Editor.Structure.Contract,
  Atlas.IDE.Editor.Structure.Hosting.Pairs,
  Atlas.IDE.Editor.Structure.Hosting.StickyQuestions,
  Atlas.IDE.Editor.Structure.Hosting.StickyScroll;

type
  TAtlasStructureComposition = record
  private class var
    FSticky: TAtlasIdeStickyScroll;
    FPairs: TAtlasEditorPairs;
  private
    /// <summary>Der laufende Kopf für die Fragen anderer; nil ohne.</summary>
    class function Current: TAtlasStickyCurrent; static;
  public
    /// <summary>Mitlaufenden Kopf anlegen (TAtlasIdeOutlineCache vorher installieren); AElements kennt die
    /// ausgeblendeten Elemente, ADefinitionJump springt bei Strg+Klick auf einen Bezeichner im Kopf.</summary>
    class procedure Install(const AElements: IAtlasEditorElements; const ADefinitionJump: TAtlasStickyJump); static;
    /// <summary>Meldet den mitlaufenden Kopf ab.</summary>
    class procedure Uninstall; static;
    /// <summary>editor.stickyScroll* neu lesen.</summary>
    class procedure ApplySettings; static;
    /// <summary>Thema der IDE geändert: Kopf neu einfärben.</summary>
    class procedure ThemeChanged; static;
    /// <summary>Der Kopf für den CodeInsight-Manager (Adapter IAtlasStickyHeader des Moduls); ohne Kopf None und
    /// False.</summary>
    class function HeaderSource: TAtlasStickyHeaderSource; static;
    /// <summary>Frage des Hovers an den Kopf einer Ansicht; ohne Kopf None.</summary>
    class function ViewSource: TAtlasStickyViewSource; static;
    /// <summary>Paarfarben und Blocklinien im Editor (#514); AElements: gezeichnete Elemente, AProblems: Befunde.
    /// </summary>
    class procedure StartPairs(const AElements: IAtlasEditorElements; const AProblems: IAtlasProblemStore); static;
    /// <summary>Paarfarben und Blocklinien abmelden.</summary>
    class procedure StopPairs; static;
    /// <summary>Laufen Paarfarben und Blocklinien?</summary>
    class function PairsStarted: Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.IDE.Editor.Structure.Contract.PairLines,
  Atlas.IDE.Editor.Structure.Providers.PairLines,
  Atlas.IDE.Editor.Structure.Providers.Plan;

{ TAtlasStructureComposition }

class procedure TAtlasStructureComposition.Install(const AElements: IAtlasEditorElements;
  const ADefinitionJump: TAtlasStickyJump);
var
  mPlan: IAtlasStickyPlan;
begin
  if FSticky = nil then
  begin
    mPlan := TAtlasStickyPlanProvider.Create;
    FSticky := TAtlasIdeStickyScroll.Create(mPlan, AElements, ADefinitionJump);
  end;
end;

class procedure TAtlasStructureComposition.Uninstall;
begin
  FreeAndNil(FSticky);
end;

class procedure TAtlasStructureComposition.ApplySettings;
begin
  if FSticky <> nil then
  begin
    FSticky.ApplySettings;
  end;
end;

class procedure TAtlasStructureComposition.ThemeChanged;
begin
  if FSticky <> nil then
  begin
    FSticky.ThemeChanged;
  end;
end;

class function TAtlasStructureComposition.HeaderSource: TAtlasStickyHeaderSource;
begin
  Result.MouseSourceAt :=
    function(AColumn: Integer; out ALine, AIndex: Integer): TAtlasStickyHit
    begin
      ALine := 0;
      AIndex := -1;
      Result := TAtlasStickyHit.None;
      if FSticky <> nil then
      begin
        Result := FSticky.MouseSourceAt(TAtlasEditorBuffer.CodeInsightView, AColumn, ALine, AIndex);
      end;
    end;
  Result.TakeCtrlClick :=
    function(const AFileName: string): Boolean
    begin
      Result := (FSticky <> nil) and FSticky.TakeCtrlClick(AFileName);
    end;
end;

class function TAtlasStructureComposition.ViewSource: TAtlasStickyViewSource;
begin
  Result := TAtlasStickyQuestions.ForHover(Current());
end;

class function TAtlasStructureComposition.Current: TAtlasStickyCurrent;
begin
  Result :=
    function: TAtlasIdeStickyScroll
    begin
      Result := FSticky;
    end;
end;

class procedure TAtlasStructureComposition.StartPairs(const AElements: IAtlasEditorElements;
  const AProblems: IAtlasProblemStore);
var
  mAnalysis: IAtlasPairAnalysis;
begin
  if FPairs = nil then
  begin
    mAnalysis := TAtlasPairAnalysisProvider.Create;
    FPairs := TAtlasEditorPairs.Create(mAnalysis, AElements, AProblems,
      TAtlasStickyQuestions.ForPairs(Current()));
  end;
end;

class procedure TAtlasStructureComposition.StopPairs;
begin
  FreeAndNil(FPairs);
end;

class function TAtlasStructureComposition.PairsStarted: Boolean;
begin
  Result := FPairs <> nil;
end;

end.
