/// <summary>Anker von Codezeilen und Methoden als Contract, damit Contracts anderer Features sie führen
/// dürfen.</summary>
/// <remarks>
/// Anker von Codezeilen (#1104) und Methoden als Contract, damit Contracts anderer Features sie führen dürfen
/// (#3093): Atlas.Plugin.Editor.LineAnchor (Suchen) und Atlas.Plugin.Editor.MethodAnchor (Erfassen) führen
/// die Typen als Alias weiter.
/// </remarks>
unit Atlas.Plugin.Editor.Contract.Anchors;

interface

type
{$SCOPEDENUMS ON}
  /// <summary>Ergebnis von TAtlasLineAnchors.Locate.</summary>
  TAtlasLineMatch = (
    /// <summary>Die Zeile steht noch an derselben Stelle.</summary>
    Same,
    /// <summary>Gleicher Inhalt an anderer Stelle (Zeilen davor eingefügt oder entfernt).</summary>
    Moved,
    /// <summary>Inhalt der Zeile geändert, die Nachbarzeilen stimmen: Der Anker bleibt dort.</summary>
    Changed,
    /// <summary>Nicht mehr zuordenbar („verwaist“).</summary>
    Orphaned);
{$SCOPEDENUMS OFF}

  /// <summary>Codezeile mit Umfeld; Texte normiert (TAtlasLineAnchors.Normalize).</summary>
  TAtlasLineAnchor = record
    /// <summary>0-basiert.</summary>
    Line: Integer;
    /// <summary>Inhalt der Zeile.</summary>
    Text: string;
    /// <summary>Zeilen davor, die nächste zuerst (Before[0] = Line - 1); höchstens ContextLines.</summary>
    Before: TArray<string>;
    /// <summary>Zeilen danach, die nächste zuerst (After[0] = Line + 1); höchstens ContextLines.</summary>
    After: TArray<string>;
    /// <summary>Gleiche Zeile, gleicher Inhalt, gleiches Umfeld.</summary>
    function SameAs(const AOther: TAtlasLineAnchor): Boolean;
  end;

  TAtlasMethodAnchor = record
    /// <summary>Voller Name der Methode, z. B. TKunde.Laden; leer außerhalb einer Methode.</summary>
    Method: string;
    /// <summary>Parametertypen der Methode (klein, mit Komma) für Überladungen.</summary>
    Signature: string;
    /// <summary>Abstand der Zeile zur Kopfzeile der Methode.</summary>
    Offset: Integer;
    Anchor: TAtlasLineAnchor;
    /// <summary>Zeile, 0-basiert.</summary>
    function Line: Integer;
    /// <summary>Gleiche Methode, Signatur, gleicher Abstand und gleicher Zeilenanker wie AOther?</summary>
    function SameAs(const AOther: TAtlasMethodAnchor): Boolean;
  end;

implementation

function SameLines(const A, B: TArray<string>): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(A) = Length(B);
  mIndex := 0;
  while Result and (mIndex < Length(A)) do
  begin
    Result := A[mIndex] = B[mIndex];
    Inc(mIndex);
  end;
end;

{ TAtlasLineAnchor }

function TAtlasLineAnchor.SameAs(const AOther: TAtlasLineAnchor): Boolean;
begin
  Result := (Line = AOther.Line) and (Text = AOther.Text) and SameLines(Before, AOther.Before) and
    SameLines(After, AOther.After);
end;

{ TAtlasMethodAnchor }

function TAtlasMethodAnchor.Line: Integer;
begin
  Result := Anchor.Line;
end;

function TAtlasMethodAnchor.SameAs(const AOther: TAtlasMethodAnchor): Boolean;
begin
  Result := Anchor.SameAs(AOther.Anchor) and (Method = AOther.Method) and (Signature = AOther.Signature) and
    (Offset = AOther.Offset);
end;

end.
