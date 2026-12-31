/// <summary>Ergebnis von „Kann auslösen“: je Exception-Klasse der kürzeste Weg und die Grenzen der Suche.</summary>
/// <remarks>
/// Ergebnis von „Kann auslösen“ (#2598): je Exception-Klasse eine Zeile mit dem kürzesten Weg vom Ziel bis zur
/// auslösenden Stelle bzw. der Fundstelle des raise, dazu offen ausgewiesene Grenzen (nicht verfolgte virtuelle
/// Aufrufe und Methodenzeiger, Knoten- oder Zeitgrenze erreicht). Gesammelt wird in
/// Atlas.Common.Semantics.RaiseAnalysis; hier stehen nur die Daten. Den Hover (Markdown und atlas.raises) schreibt
/// Lsp.Internals.Hover.Raises.</remarks>
unit Atlas.Common.Semantics.RaisedExceptions;

interface

type
{$SCOPEDENUMS ON}
  /// <summary>Woher die Klasse bekannt ist.</summary>
  TRaiseOrigin = (
    /// <summary>raise EFoo.Create… im Rumpf.</summary>
    Statement,
    /// <summary>&lt;exception cref&gt; der XMLDoc.</summary>
    XmlDoc,
    /// <summary>Bekannte Routine der RTL ohne XMLDoc (TKnownRaises).</summary>
    Library_);
{$SCOPEDENUMS OFF}

  TRaisedException = record
    ClassName: string;
    Origin: TRaiseOrigin;
    /// <summary>Aufgerufene Routinen vom Ziel aus bis zur auslösenden, ohne das Ziel; leer, wenn das Ziel selbst
    /// auslöst.</summary>
    Path: TArray<string>;
    /// <summary>Fundstelle: das raise, bei XmlDoc und Library_ der Aufruf in der letzten verfolgten Routine; Line
    /// ab 0, -1 ohne.</summary>
    FileName: string;
    Line: Integer;
    /// <summary>Unit der Klasse bei Library_ ('' sonst).</summary>
    UnitName: string;
  end;

  TRaisedExceptions = record
  public
    /// <summary>Name des Ziels für den Pfad („← Load“).</summary>
    Target: string;
    /// <summary>Verfolgte Aufrufebenen.</summary>
    Depth: Integer;
    Items: TArray<TRaisedException>;
    /// <summary>Nicht verfolgte Aufrufe über virtual/Interface bzw. Methodenzeiger.</summary>
    Virtuals: Integer;
    Pointers: Integer;
    /// <summary>Knoten- oder Zeitgrenze erreicht: Es kann mehr geben.</summary>
    Truncated: Boolean;
    /// <summary>Keine Exception gefunden und die Suche vollständig?</summary>
    function IsEmpty: Boolean;
    /// <summary>Wurde alles verfolgt (keine offenen virtuellen Aufrufe oder Methodenzeiger, keine Grenze
    /// erreicht)?</summary>
    function IsComplete: Boolean;
    /// <summary>Weg zur Anzeige: „TFileStream.Create ← ReadText ← Load“; '' ohne Weg.</summary>
    function PathText(const AItem: TRaisedException): string;
  end;

implementation

{ TRaisedExceptions }

function TRaisedExceptions.IsEmpty: Boolean;
begin
  Result := (Length(Items) = 0) and IsComplete;
end;

function TRaisedExceptions.IsComplete: Boolean;
begin
  Result := (Virtuals = 0) and (Pointers = 0) and not Truncated;
end;

function TRaisedExceptions.PathText(const AItem: TRaisedException): string;
var
  mIndex: Integer;
begin
  Result := '';
  if Length(AItem.Path) = 0 then
  begin
    Exit;
  end;
  for mIndex := High(AItem.Path) downto 0 do
  begin
    Result := Result + AItem.Path[mIndex] + ' ← ';
  end;
  Result := Result + Target;
end;

end.
