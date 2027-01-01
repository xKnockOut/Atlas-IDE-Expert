/// <summary>Auswahl erweitern und verkleinern: Schritte aus der Kette der umgebenden Bereiche des Servers.</summary>
/// <remarks>
/// Auswahl erweitern und verkleinern (#399), Teil ohne Open Tools API. Der
/// Server liefert zu einer Position die Kette der umgebenden Bereiche
/// (textDocument/selectionRange, innen zuerst: Bezeichner, Ausdruck,
/// Anweisung, Block, Routine, … Datei).
/// - Erweitern wählt den kleinsten Bereich, der die Auswahl echt enthält.
/// - Verkleinern wählt den größten Bereich, der echt in der Auswahl liegt;
///   gibt es keinen, bleibt eine leere Auswahl an ihrem Anfang.
/// Die Kette wird am Anker geholt (der Cursor beim ersten Erweitern), solange
/// die Auswahl ihn enthält; so führt Verkleinern zum Ausgangspunkt zurück.</remarks>
unit Atlas.IDE.Editor.Selection.Internals.Steps;

interface

uses
  Atlas.Plugin.Lsp.TextChanges;

type
  TAtlasSelectionSteps = class
  public
    /// <summary>Nächstgrößerer Bereich der Kette um ACurrent; False, wenn keiner mehr kommt.</summary>
    class function Expand(const AChain: TArray<TLspRange>; const ACurrent: TLspRange;
      out ANext: TLspRange): Boolean; static;
    /// <summary>Nächstkleinerer Bereich in ACurrent; False bei leerer Auswahl.</summary>
    class function Shrink(const AChain: TArray<TLspRange>; const ACurrent: TLspRange;
      out ANext: TLspRange): Boolean; static;
    /// <summary>Wo die Kette geholt wird: am Anker, solange ACurrent ihn enthält, sonst am Anfang der
    /// Auswahl.</summary>
    class function ChainPosition(const ACurrent: TLspRange; AHasAnchor: Boolean;
      const AAnchor: TLspTextPosition): TLspTextPosition; static;
  end;

implementation

{ TAtlasSelectionSteps }

class function TAtlasSelectionSteps.Expand(const AChain: TArray<TLspRange>; const ACurrent: TLspRange;
  out ANext: TLspRange): Boolean;
var
  mRange: TLspRange;
begin
  for mRange in AChain do
  begin
    if mRange.Contains(ACurrent) and not mRange.Same(ACurrent) then
    begin
      ANext := mRange;
      Exit(True);
    end;
  end;
  ANext := ACurrent;
  Result := False;
end;

class function TAtlasSelectionSteps.Shrink(const AChain: TArray<TLspRange>; const ACurrent: TLspRange;
  out ANext: TLspRange): Boolean;
var
  mIndex: Integer;
begin
  ANext := ACurrent;
  if ACurrent.IsEmpty then
  begin
    Exit(False);
  end;
  // Von außen nach innen: der erste Bereich, der echt in der Auswahl liegt.
  for mIndex := High(AChain) downto 0 do
  begin
    if ACurrent.Contains(AChain[mIndex]) and not AChain[mIndex].Same(ACurrent) and not AChain[mIndex].IsEmpty then
    begin
      ANext := AChain[mIndex];
      Exit(True);
    end;
  end;
  ANext.EndPos := ACurrent.StartPos;
  Result := True;
end;

class function TAtlasSelectionSteps.ChainPosition(const ACurrent: TLspRange; AHasAnchor: Boolean;
  const AAnchor: TLspTextPosition): TLspTextPosition;
var
  mAnchor: TLspRange;
begin
  Result := ACurrent.StartPos;
  if not AHasAnchor then
  begin
    Exit;
  end;
  mAnchor.StartPos := AAnchor;
  mAnchor.EndPos := AAnchor;
  if ACurrent.Contains(mAnchor) then
  begin
    Result := AAnchor;
  end;
end;

end.
