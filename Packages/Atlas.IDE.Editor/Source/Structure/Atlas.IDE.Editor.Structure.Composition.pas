unit Atlas.IDE.Editor.Structure.Composition;

// Setzt das Feature Struktur zusammen: Die Rechnung des mitlaufenden Kopfs (Providers) geht ins Hosting
// (TAtlasIdeStickyScroll); der Kopf meldet sich als IAtlasStickyHeader beim CodeInsight-Manager (#2935), damit
// Tooltip und Gehe zu Definition der IDE ihn in der Ansicht von Code Insight fragen. Die Paarfarben und Blocklinien
// im Editor (#514) startet und stoppt die Feature-Tabelle des Moduls. Nur im Hauptthread.

interface

uses
  ToolsAPI,
  Atlas.IDE.Base.Foundation.CodeInsight;

type
  /// <summary>Sprung zur Definition des Bezeichners in AFileName an ALine, ACharacter (0-basiert).</summary>
  TAtlasStructureJump = reference to procedure(const AFileName: string; ALine, ACharacter: Integer);

  TAtlasStructureComposition = record
  private class var
    FPairs: TObject;
  public
    /// <summary>Mitlaufenden Kopf anlegen (TAtlasIdeOutlineCache vorher installieren).</summary>
    class procedure Install; static;
    class procedure Uninstall; static;
    /// <summary>editor.stickyScroll* neu lesen.</summary>
    class procedure ApplySettings; static;
    class procedure ThemeChanged; static;
    /// <summary>Sprung für Strg+Klick auf einen Bezeichner im Kopf; nil meldet ab.</summary>
    class procedure SetDefinitionJump(const AJump: TAtlasStructureJump); static;
    /// <summary>Der Kopf für den CodeInsight-Manager.</summary>
    class function NewStickyHeader: IAtlasStickyHeader; static;
    /// <summary>Was der Kopf von AView am Mauspunkt AX, AY in Spalte AColumn (1-basiert) zeigt; bei Source die Stelle
    /// ALine (1-basiert), AIndex (0-basiert).</summary>
    class function SourceAt(const AView: IOTAEditView; AX, AY, AColumn: Integer; out ALine,
      AIndex: Integer): TAtlasStickyHit; static;
    /// <summary>Paarfarben und Blocklinien im Editor (#514).</summary>
    class procedure StartPairs; static;
    class procedure StopPairs; static;
    class function PairsStarted: Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.IDE.Editor.Structure.Contract,
  Atlas.IDE.Editor.Structure.Providers.Plan,
  Atlas.IDE.Editor.Structure.Hosting.StickyScroll,
  Atlas.IDE.Editor.Structure.Hosting.Pairs;

type
  /// <summary>Der mitlaufende Kopf als IAtlasStickyHeader, in der Ansicht, in der Code Insight läuft.</summary>
  TStickyHeaderAdapter = class(TInterfacedObject, IAtlasStickyHeader)
  public
    function MouseSourceAt(AColumn: Integer; out ALine, AIndex: Integer): TAtlasStickyHit;
    function TakeCtrlClick(const AFileName: string): Boolean;
  end;

function HitOf(AHit: Atlas.IDE.Editor.Structure.Hosting.StickyScroll.TAtlasStickyHit): TAtlasStickyHit;
begin
  case AHit of
    Atlas.IDE.Editor.Structure.Hosting.StickyScroll.TAtlasStickyHit.Source:
      Result := TAtlasStickyHit.Source;
    Atlas.IDE.Editor.Structure.Hosting.StickyScroll.TAtlasStickyHit.Covered:
      Result := TAtlasStickyHit.Covered;
  else
    Result := TAtlasStickyHit.None;
  end;
end;

{ TStickyHeaderAdapter }

function TStickyHeaderAdapter.MouseSourceAt(AColumn: Integer; out ALine, AIndex: Integer): TAtlasStickyHit;
begin
  Result := HitOf(TAtlasIdeStickyScroll.MouseSourceAt(TAtlasEditorBuffer.CodeInsightView, AColumn, ALine, AIndex));
end;

function TStickyHeaderAdapter.TakeCtrlClick(const AFileName: string): Boolean;
begin
  Result := TAtlasIdeStickyScroll.TakeCtrlClick(AFileName);
end;

{ TAtlasStructureComposition }

class procedure TAtlasStructureComposition.Install;
var
  mPlan: IAtlasStickyPlan;
begin
  mPlan := TAtlasStickyPlanProvider.Create;
  TAtlasIdeStickyScroll.Install(mPlan);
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

class function TAtlasStructureComposition.NewStickyHeader: IAtlasStickyHeader;
begin
  Result := TStickyHeaderAdapter.Create;
end;

class function TAtlasStructureComposition.SourceAt(const AView: IOTAEditView; AX, AY, AColumn: Integer; out ALine,
  AIndex: Integer): TAtlasStickyHit;
begin
  Result := HitOf(TAtlasIdeStickyScroll.SourceAt(AView, AX, AY, AColumn, ALine, AIndex));
end;

class procedure TAtlasStructureComposition.StartPairs;
begin
  if FPairs = nil then
  begin
    FPairs := TAtlasEditorPairs.Create;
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
