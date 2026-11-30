unit Atlas.Plugin.Completion.Snippets;

// Daten der Code-Vorlagen (#51): Vorlage, Liste und eingesetzter Text mit Platzhaltern. Lesen, Schreiben und
// Einsetzen bleiben in Atlas.Plugin.Completion.SnippetFormat; die Records gehen über Package-Grenzen (#2935).

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Herkunft; bei gleichem Kürzel gilt User vor Ide vor BuiltIn.</summary>
  TAtlasSnippetOrigin = (BuiltIn, Ide, User);

  TAtlasSnippet = record
    /// <summary>Anzeigename, z. B. „try…finally mit Create/Free“; '' = Prefix.</summary>
    Name: string;
    /// <summary>Kürzel, nach dem die Liste filtert, z. B. "tryf".</summary>
    Prefix: string;
    Description: string;
    /// <summary>Text mit Platzhaltern, Zeilen mit #10.</summary>
    Body: string;
    Origin: TAtlasSnippetOrigin;
    /// <summary>Datei einer eigenen Vorlage; '' bei mitgelieferten.</summary>
    FileName: string;
    /// <summary>Postfix-Vorlage (#188): Kürzel hinter "Ausdruck."; $expr im Text steht für den Ausdruck.</summary>
    Postfix: Boolean;
    /// <summary>Bedingung einer Postfix-Vorlage: Merkmal oder Typname; '' = jeder Ausdruck.</summary>
    TypeCondition: string;
    /// <summary>Kontext im Erzeugen-Menü (#719): statement, declaration, any oder Orte des Servers, kommagetrennt;
    /// '' = überall.</summary>
    Context: string;
    /// <summary>Dateivorlage (#759): "unit", "form" oder "test"; '' = Code-Vorlage.</summary>
    FileKind: string;
  end;

  TAtlasSnippetList = TArray<TAtlasSnippet>;

  /// <summary>Platzhalter im eingesetzten Text.</summary>
  TAtlasSnippetStop = record
    /// <summary>0 = Endposition.</summary>
    Number: Integer;
    /// <summary>0-basiert, UTF-16-Einheiten ab dem Anfang des eingesetzten Texts.</summary>
    Start: Integer;
    Length: Integer;
  end;

  TAtlasSnippetExpansion = record
    Text: string;
    /// <summary>In Textreihenfolge.</summary>
    Stops: TArray<TAtlasSnippetStop>;
    /// <summary>Gibt es Platzhalter mit Nummer ab 1?</summary>
    function HasPlaceholders: Boolean;
  end;

implementation

{ TAtlasSnippetExpansion }

function TAtlasSnippetExpansion.HasPlaceholders: Boolean;
var
  mStop: TAtlasSnippetStop;
begin
  Result := False;
  for mStop in Stops do
  begin
    if mStop.Number > 0 then
    begin
      Exit(True);
    end;
  end;
end;

end.
