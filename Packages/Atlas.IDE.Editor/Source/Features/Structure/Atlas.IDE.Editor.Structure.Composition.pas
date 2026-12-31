/// <summary>Setzt das Feature Struktur zusammen: mitlaufender Kopf, Paarfarben und Blocklinien.</summary>
/// <remarks>
/// Setzt das Feature Struktur zusammen: Die Rechnung des mitlaufenden Kopfs (Providers) geht ins Hosting
/// (TAtlasIdeStickyScroll); HeaderSource reicht den Kopf dem Adapter IAtlasStickyHeader des Moduls für den
/// CodeInsight-Manager (#2935), damit Tooltip und Gehe zu Definition der IDE ihn in der Ansicht von Code Insight
/// fragen. Die Paarfarben und Blocklinien
/// im Editor (#514) startet und stoppt die Feature-Tabelle des Moduls. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Structure.Composition;

interface

uses
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Editor.Structure.Contract;

type
  /// <summary>Sprung zur Definition des Bezeichners in AFileName an ALine, ACharacter (0-basiert).</summary>
  TAtlasStructureJump = reference to procedure(const AFileName: string; ALine, ACharacter: Integer);

  TAtlasStructureComposition = record
  private class var
    FPairs: TObject;
  public
    /// <summary>Mitlaufenden Kopf anlegen (TAtlasIdeOutlineCache vorher installieren); AElements kennt die
    /// ausgeblendeten Elemente.</summary>
    class procedure Install(const AElements: IAtlasEditorElements); static;
    /// <summary>Meldet den mitlaufenden Kopf ab.</summary>
    class procedure Uninstall; static;
    /// <summary>editor.stickyScroll* neu lesen.</summary>
    class procedure ApplySettings; static;
    /// <summary>Thema der IDE geändert: Kopf neu einfärben.</summary>
    class procedure ThemeChanged; static;
    /// <summary>Sprung für Strg+Klick auf einen Bezeichner im Kopf; nil meldet ab.</summary>
    class procedure SetDefinitionJump(const AJump: TAtlasStructureJump); static;
    /// <summary>Der Kopf für den CodeInsight-Manager (Adapter IAtlasStickyHeader des Moduls).</summary>
    class function HeaderSource: TAtlasStickyHeaderSource; static;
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
  Atlas.IDE.Editor.Structure.Providers.Plan,
  Atlas.IDE.Editor.Structure.Hosting.StickyScroll,
  Atlas.IDE.Editor.Structure.Hosting.Pairs;

{ TAtlasStructureComposition }

class procedure TAtlasStructureComposition.Install(const AElements: IAtlasEditorElements);
var
  mPlan: IAtlasStickyPlan;
begin
  mPlan := TAtlasStickyPlanProvider.Create;
  TAtlasIdeStickyScroll.Install(mPlan, AElements);
end;

class procedure TAtlasStructureComposition.Uninstall;
begin
  TAtlasIdeStickyScroll.Uninstall;
end;

class procedure TAtlasStructureComposition.ApplySettings;
begin
  TAtlasIdeStickyScroll.ApplySettings;
end;

class procedure TAtlasStructureComposition.ThemeChanged;
begin
  TAtlasIdeStickyScroll.ThemeChanged;
end;

class procedure TAtlasStructureComposition.SetDefinitionJump(const AJump: TAtlasStructureJump);
var
  mJump: TAtlasStickyJump;
begin
  mJump := nil;
  if Assigned(AJump) then
  begin
    mJump :=
      procedure(const AFileName: string; ALine, ACharacter: Integer)
      begin
        AJump(AFileName, ALine, ACharacter);
      end;
  end;
  TAtlasIdeStickyScroll.SetDefinitionJump(mJump);
end;

class function TAtlasStructureComposition.HeaderSource: TAtlasStickyHeaderSource;
begin
  Result.MouseSourceAt :=
    function(AColumn: Integer; out ALine, AIndex: Integer): TAtlasStickyHit
    begin
      Result := TAtlasIdeStickyScroll.MouseSourceAt(TAtlasEditorBuffer.CodeInsightView, AColumn, ALine, AIndex);
    end;
  Result.TakeCtrlClick :=
    function(const AFileName: string): Boolean
    begin
      Result := TAtlasIdeStickyScroll.TakeCtrlClick(AFileName);
    end;
end;

class procedure TAtlasStructureComposition.StartPairs(const AElements: IAtlasEditorElements;
  const AProblems: IAtlasProblemStore);
begin
  if FPairs = nil then
  begin
    FPairs := TAtlasEditorPairs.Create(AElements, AProblems);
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
