/// <summary>Was die Schnellbefehle mit "/" untereinander austauschen: Kontext der Befehlszeile und Befehl.</summary>
/// <remarks>
/// Die Befehls-Units (*Commands) binden für das Register nur diese Unit ein, das Register in
/// Editing.Internals.SlashCommands bindet die Befehls-Units ein (#293, #1450); so entsteht kein Unit-Zyklus.</remarks>
unit Editing.Internals.SlashContext;

interface

uses
  Atlas.Common.Pascal.Contract,
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Configuration.Contract,
  Editing.Contract;

type
  /// <summary>Ort und Inhalt der Befehlszeile.</summary>
  TSlashContext = record
    /// <summary>Ganzer Text der Datei, Befehlszeile noch enthalten.</summary>
    Text: string;
    /// <summary>Zeile des Befehls ab 0.</summary>
    Line: Integer;
    /// <summary>Ganze Befehlszeile.</summary>
    LineText: string;
    Name: string;
    /// <summary>Text nach dem Namen, ohne führende und folgende Leerzeichen.</summary>
    Arguments: string;
    Namespaces: TArray<string>;
    /// <summary>Symbolindex für Vorfahren und Interfaces aus anderen Units (#295); nil ohne.</summary>
    Index: ISymbolIndex;
    /// <summary>Eingestellte Delphi-Version (BDS-Nummer, #109); '' = unbekannt, alles erlaubt.</summary>
    DelphiVersion: string;
    /// <summary>Formatstil der Datei (#43); die Einrückung der Änderungen setzt Reindent danach um.</summary>
    Style: TFormatStyle;
    /// <summary>URI der Datei; '' ohne.</summary>
    Uri: string;
    /// <summary>Projekt und Editor; nil ohne (z. B. bei der Prüfung stehen gebliebener Zeilen).</summary>
    Host: ISlashHost;
    /// <summary>Aktionen, die erst nach erfolgreichem Befehl laufen (Defer); bei Hinweisen verworfen. nil, wenn
    /// nichts ausgeführt werden soll.</summary>
    Actions: TList<TProc>;
    /// <summary>Umschließen nur bis vor diese Zeile (Markierung im Erzeugen-Menü, #719); 0 = bis zum Ende des
    /// umgebenden Blocks.</summary>
    WrapUntil: Integer;
    /// <summary>Symbole, Includes und Declared je Datei aus ihrem Projekt; nil = Vordefinitionen.</summary>
    SourceOf: TPascalSourceFunc;
    /// <summary>Merkt AAction für nach dem Befehl vor; ohne Actions ohne Wirkung.</summary>
    procedure Defer(const AAction: TProc);
  end;

  /// <summary>Führt den Befehl aus. False mit AReason, wenn er hier nicht passt.</summary>
  TSlashExecute = reference to function(const AContext: TSlashContext; out AEdits: TArray<TTextEdit>;
    out AReason: string): Boolean;

  TSlashCommand = record
    Name: string;
    Summary: string;
    Example: string;
    Execute: TSlashExecute;
    /// <summary>Befehl AName mit Zusammenfassung ASummary, Beispiel AExample und Ausführung AExecute.</summary>
    class function Create(const AName, ASummary, AExample: string; const AExecute: TSlashExecute): TSlashCommand;
      static;
  end;

  /// <summary>Trägt einen Befehl ins Register ein; so melden die Befehls-Units ihre Befehle, ohne das Register
  /// selbst einzubinden (#1450).</summary>
  TSlashRegister = reference to procedure(const ACommand: TSlashCommand);

implementation

{ TSlashCommand }

class function TSlashCommand.Create(const AName, ASummary, AExample: string;
  const AExecute: TSlashExecute): TSlashCommand;
begin
  Result.Name := AName;
  Result.Summary := ASummary;
  Result.Example := AExample;
  Result.Execute := AExecute;
end;

{ TSlashContext }

procedure TSlashContext.Defer(const AAction: TProc);
begin
  if Actions <> nil then
  begin
    Actions.Add(AAction);
  end;
end;

end.
