/// <summary>Datentypen von „Test daraus anlegen …“, die Ablauf und Dialog teilen.</summary>
/// <remarks>
/// Datentypen von „Test daraus anlegen …“ (#1873), die Ablauf und Dialog teilen.</remarks>
unit Atlas.IDE.Tests.Testing.Contract.FromDebugStop;

interface

type
  /// <summary>Parameter oder Feld der getesteten Methode mit dem Wert beim Halt.</summary>
  TAtlasStopValueRow = record
    Name: string;
    TypeName: string;
    /// <summary>const, var, out oder ''.</summary>
    Modifier: string;
    /// <summary>Feld der Klasse statt Parameter.</summary>
    Field: Boolean;
    /// <summary>Der Test kann das Feld setzen (public, published); Parameter immer.</summary>
    Accessible: Boolean;
    /// <summary>Text, wie der Debugger ihn zeigt; '' = nicht gelesen.</summary>
    Text: string;
    /// <summary>Delphi-Literal laut Server; '' vor der zweiten Antwort.</summary>
    Literal: string;
    /// <summary>Der Server übernimmt den Wert nicht (Objekt, Zeiger, Record, zu langes Array): TODO im Test.</summary>
    Todo: Boolean;
    /// <summary>Im Test verwenden (Dialog).</summary>
    Chosen: Boolean;
  end;

  TAtlasStopValueRows = TArray<TAtlasStopValueRow>;

  /// <summary>Antwort auf "describe".</summary>
  TAtlasStopDescription = record
    /// <summary>Warum es keinen Test gibt; '' wenn alles da ist.</summary>
    Reason: string;
    /// <summary>„TGewicht.Parse“.</summary>
    Target: string;
    ClassName: string;
    Method: string;
    ClassMethod: Boolean;
    ResultType: string;
    TestUnit: string;
    TestUnitExists: Boolean;
    TestName: string;
    Rows: TAtlasStopValueRows;
    /// <summary>Anzahl der Zeilen, die Parameter sind (ohne Felder).</summary>
    function ParameterCount: Integer;
  end;

  /// <summary>Was im Dialog gewählt wurde bzw. vom Halt kommt.</summary>
  TAtlasStopChoice = record
    /// <summary>Soll die Exception ExceptionClass werfen statt zu funktionieren.</summary>
    Raises: Boolean;
    Expected: string;
    ExceptionClass: string;
    TestName: string;
    MaxArray: Integer;
    StoppedAt: string;
  end;

  /// <summary>Antwort auf "create".</summary>
  TAtlasStopCreated = record
    Reason: string;
    Uri: string;
    TestName: string;
    Fixture: string;
  end;

implementation

{ Methoden }

function TAtlasStopDescription.ParameterCount: Integer;
var
  mRow: TAtlasStopValueRow;
begin
  Result := 0;
  for mRow in Rows do
  begin
    if not mRow.Field then
    begin
      Inc(Result);
    end;
  end;
end;

end.
