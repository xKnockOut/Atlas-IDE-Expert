/// <summary>Fragen der Paarfarben und des Hovers an den mitlaufenden Kopf, der gerade läuft.</summary>
/// <remarks>
/// Paarfarben (Blocklinien) und Hover halten den Kopf nicht selbst: Er kommt und geht mit den Editorwerkzeugen. Jede
/// Frage sucht ihn neu; ohne Kopf kommt die leere Antwort.</remarks>
unit Atlas.IDE.Editor.Structure.Hosting.StickyQuestions;

interface

uses
  ToolsAPI,
  ToolsAPI.Editor,
  Atlas.IDE.Editor.Structure.Contract,
  Atlas.IDE.Editor.Structure.Hosting.Pairs,
  Atlas.IDE.Editor.Structure.Hosting.StickyScroll;

type
  /// <summary>Der Kopf, der gerade läuft; nil ohne.</summary>
  TAtlasStickyCurrent = reference to function: TAtlasIdeStickyScroll;

  /// <summary>SourceAt des laufenden Kopfs für den Hover.</summary>
  TAtlasStickyViewSource = reference to function(const AView: IOTAEditView; AX, AY, AColumn: Integer; out ALine,
    AIndex: Integer): TAtlasStickyHit;

  /// <summary>Fragen anderer Zeichner und des Hovers an den Kopf, der zum Zeitpunkt der Frage läuft; sie dürfen ihn
  /// überleben.</summary>
  TAtlasStickyQuestions = record
  public
    /// <summary>Fragen der Paarfarben; ohne Kopf 0 Zeilen und False.</summary>
    class function ForPairs(const ACurrent: TAtlasStickyCurrent): TAtlasPairsHeader; static;
    /// <summary>Frage des Hovers; ohne Kopf None, Zeile 0 und Zeichen -1.</summary>
    class function ForHover(const ACurrent: TAtlasStickyCurrent): TAtlasStickyViewSource; static;
  end;

implementation

{ TAtlasStickyQuestions }

class function TAtlasStickyQuestions.ForPairs(const ACurrent: TAtlasStickyCurrent): TAtlasPairsHeader;
begin
  Result.CoverRows :=
    function(const AContext: INTACodeEditorPaintContext): Integer
    var
      mSticky: TAtlasIdeStickyScroll;
    begin
      Result := 0;
      mSticky := ACurrent();
      if mSticky <> nil then
      begin
        Result := mSticky.CoverRows(AContext);
      end;
    end;
  Result.TaperBelow :=
    function(const AFileName: string; AColumn: Integer): Boolean
    var
      mSticky: TAtlasIdeStickyScroll;
    begin
      mSticky := ACurrent();
      Result := (mSticky <> nil) and mSticky.TaperBelow(AFileName, AColumn);
    end;
end;

class function TAtlasStickyQuestions.ForHover(const ACurrent: TAtlasStickyCurrent): TAtlasStickyViewSource;
begin
  Result :=
    function(const AView: IOTAEditView; AX, AY, AColumn: Integer; out ALine, AIndex: Integer): TAtlasStickyHit
    var
      mSticky: TAtlasIdeStickyScroll;
    begin
      ALine := 0;
      AIndex := -1;
      Result := TAtlasStickyHit.None;
      mSticky := ACurrent();
      if mSticky <> nil then
      begin
        Result := mSticky.SourceAt(AView, AX, AY, AColumn, ALine, AIndex);
      end;
    end;
end;

end.
