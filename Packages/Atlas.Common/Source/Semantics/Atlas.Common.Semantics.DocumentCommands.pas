/// <summary>Gemeinsame Basis der Befehle des Servers, die ein Dokument und die Namensauflösung brauchen.</summary>
/// <remarks>Prüft Argumente, Einstellung und geöffnetes Dokument an einer Stelle. Die Dienste kommen vom Server
/// (TDocumentCommandServices); die Klasse selbst meldet keinen Befehl an.</remarks>
unit Atlas.Common.Semantics.DocumentCommands;

interface

uses
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Semantics.NameResolver;

type
  /// <summary>Liste von Namen, z. B. Dateien des Projekts oder Namensräume.</summary>
  TDocumentNamesFunc = reference to function: TArray<string>;
  /// <summary>Projekt einer Datei; False ohne.</summary>
  TDocumentProjectFunc = reference to function(const AFileName: string; out AProject: TProjectInfo): Boolean;

  /// <summary>Was die Befehle vom Server brauchen.</summary>
  TDocumentCommandServices = record
    Logger: ILogger;
    Documents: IDocumentStore;
    Index: ISymbolIndex;
    /// <summary>Lädt eine Unit in den Index, wenn sie fehlt.</summary>
    EnsureUnit: TEnsureUnitFunc;
    /// <summary>Namensräume des Projekts.</summary>
    Namespaces: TDocumentNamesFunc;
    /// <summary>Geöffnete Dokumente vor der Platte.</summary>
    ReadText: TDocumentReadText;
    /// <summary>Quelle der Symbole je Datei (Projekt); nil = Vordefinitionen.</summary>
    SourceOf: TPascalSourceFunc;
    /// <summary>Projekt des Arbeitsbereichs einer Datei.</summary>
    ProjectFor: TDocumentProjectFunc;
  end;

  /// <summary>Basis der Befehle: Zugriff auf die Dienste und die Prüfungen, die jeder Befehl braucht.</summary>
  TDocumentCommands = class(TInterfacedObject)
  private
    FServices: TDocumentCommandServices;
  protected
    /// <summary>Code-Aktion: eingeschaltet, Datei geöffnet und eine .pas-Datei.</summary>
    function TryOpen(const AUri: string; AEnabled: Boolean; out ADocument: ITextDocument): Boolean; overload;
    /// <summary>Wie TryOpen für die Endungen AExtensions.</summary>
    function TryOpen(const AUri: string; AEnabled: Boolean; const AExtensions: array of string;
      out ADocument: ITextDocument): Boolean; overload;
    /// <summary>Befehl: das geöffnete Dokument, sonst EJsonRpcError.</summary>
    function Open(const AUri: string): ITextDocument; overload;
    /// <summary>Befehl: eingeschaltet (sonst EJsonRpcError mit ADisabled) und das geöffnete Dokument.</summary>
    function Open(const AUri: string; AEnabled: Boolean; const ADisabled: string): ITextDocument; overload;
    /// <summary>Namensauflösung mit den Namensräumen des Projekts; der Aufrufer gibt sie frei.</summary>
    function NewResolver: TNameResolver;
    /// <summary>Liest den Text von AFileName.</summary>
    function ReadText(const AFileName: string; out AText: string): Boolean;
    /// <summary>Lädt die Unit AUnitName in den Index, wenn sie fehlt; True, wenn sie danach da ist.</summary>
    function EnsureUnit(const AUnitName: string): Boolean;
    /// <summary>Die Datei liegt auf der Platte oder ist im Editor geöffnet.</summary>
    function SourceExists(const AFileName: string): Boolean;
    /// <summary>Projekt der Datei AFileName; False ohne.</summary>
    function Project(const AFileName: string; out AProject: TProjectInfo): Boolean;
    /// <summary>Nur Zahlen ins Log, keine Namen und Pfade (#647).</summary>
    procedure Log(const AText: string);
    /// <summary>EJsonRpcError (RequestFailed) mit ADisabled, wenn AEnabled nicht gilt.</summary>
    class procedure Allow(AEnabled: Boolean; const ADisabled: string); static;
    /// <summary>EJsonRpcError (InvalidParams) mit AMissing, wenn weniger als ACount Argumente da sind.</summary>
    class procedure Require(const AArguments: TJSONArray; ACount: Integer; const AMissing: string); overload; static;
    /// <summary>Wie oben für die Argumente ANames (je eins); die Meldung nennt sie in der Sprache der Texte.</summary>
    class procedure Require(const AArguments: TJSONArray; const ANames: array of string); overload; static;
    /// <summary>Meldung für Allow und Open: Befehl AName ist über die Einstellung ASetting abgeschaltet.</summary>
    class function Disabled(const AName, ASetting: string): string; static;
    /// <summary>Zahl im Feld AName der Antwort; 0, wenn das Feld fehlt oder keine Zahl ist.</summary>
    class function Number(const AAnswer: TJSONObject; const AName: string): Integer; static;
    /// <summary>Länge der Liste im Feld AName der Antwort; 0, wenn das Feld fehlt oder keine Liste ist.</summary>
    class function Count(const AAnswer: TJSONObject; const AName: string): Integer; static;
    /// <summary>Lesen einer Datei (offenes Dokument vor der Platte) für die Kontexte der Refactorings.</summary>
    property Reader: TDocumentReadText read FServices.ReadText;
    /// <summary>Quelle der Symbole je Datei (Projekt), für Syntaxbäume wie im Editor.</summary>
    property SourceOf: TPascalSourceFunc read FServices.SourceOf;
    /// <summary>Gemeinsamer Symbolindex.</summary>
    property Index: ISymbolIndex read FServices.Index;
    /// <summary>Dokumentspeicher.</summary>
    property Documents: IDocumentStore read FServices.Documents;
  public
    /// <summary>Befehle mit den Diensten AServices.</summary>
    constructor Create(const AServices: TDocumentCommandServices);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Common.Documents.Uris,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Localization.RequestTexts,
  Atlas.Common.Localization.Texts;

type
{$SCOPEDENUMS ON}
  TDocumentCommandText = (NotOpen, Disabled);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TDocumentCommandText] of TAtlasText = (
    (De: 'Die Datei ist nicht geöffnet.'; En: 'The file is not open.'),
    (De: '"%s" ist abgeschaltet (%s).'; En: '"%s" is turned off (%s).'));

{ TDocumentCommands }

constructor TDocumentCommands.Create(const AServices: TDocumentCommandServices);
begin
  inherited Create;
  FServices := AServices;
end;

function TDocumentCommands.TryOpen(const AUri: string; AEnabled: Boolean; out ADocument: ITextDocument): Boolean;
begin
  Result := TryOpen(AUri, AEnabled, ['.pas'], ADocument);
end;

function TDocumentCommands.TryOpen(const AUri: string; AEnabled: Boolean; const AExtensions: array of string;
  out ADocument: ITextDocument): Boolean;
begin
  ADocument := nil;
  Result := AEnabled and MatchText(ExtractFileExt(TDocumentUris.ToPath(AUri)), AExtensions) and
    FServices.Documents.TryGet(AUri, ADocument);
end;

function TDocumentCommands.Open(const AUri: string): ITextDocument;
begin
  if not FServices.Documents.TryGet(AUri, Result) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cRequestFailed, cTexts[TDocumentCommandText.NotOpen].Text);
  end;
end;

function TDocumentCommands.Open(const AUri: string; AEnabled: Boolean; const ADisabled: string): ITextDocument;
begin
  Allow(AEnabled, ADisabled);
  Result := Open(AUri);
end;

function TDocumentCommands.NewResolver: TNameResolver;
begin
  Result := TNameResolver.Create(FServices.Index, FServices.EnsureUnit);
  Result.Namespaces := FServices.Namespaces();
end;

function TDocumentCommands.ReadText(const AFileName: string; out AText: string): Boolean;
begin
  Result := FServices.ReadText(AFileName, AText);
end;

function TDocumentCommands.EnsureUnit(const AUnitName: string): Boolean;
begin
  Result := FServices.EnsureUnit(AUnitName);
end;

function TDocumentCommands.SourceExists(const AFileName: string): Boolean;
var
  mOpen: ITextDocument;
begin
  Result := FileExists(AFileName) or FServices.Documents.TryGet(TDocumentUris.FromPath(AFileName), mOpen);
end;

function TDocumentCommands.Project(const AFileName: string; out AProject: TProjectInfo): Boolean;
begin
  Result := FServices.ProjectFor(AFileName, AProject);
end;

procedure TDocumentCommands.Log(const AText: string);
begin
  FServices.Logger.Info(AText);
end;

class procedure TDocumentCommands.Allow(AEnabled: Boolean; const ADisabled: string);
begin
  if not AEnabled then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cRequestFailed, ADisabled);
  end;
end;

class procedure TDocumentCommands.Require(const AArguments: TJSONArray; ACount: Integer; const AMissing: string);
begin
  if (AArguments = nil) or (AArguments.Count < ACount) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, AMissing);
  end;
end;

class procedure TDocumentCommands.Require(const AArguments: TJSONArray; const ANames: array of string);
begin
  if (AArguments = nil) or (AArguments.Count < Length(ANames)) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, TRequestTexts.Missing(ANames));
  end;
end;

class function TDocumentCommands.Disabled(const AName, ASetting: string): string;
begin
  Result := cTexts[TDocumentCommandText.Disabled].Fmt([AName, ASetting]);
end;

class function TDocumentCommands.Number(const AAnswer: TJSONObject; const AName: string): Integer;
var
  mValue: TJSONValue;
begin
  Result := 0;
  mValue := AAnswer.GetValue(AName);
  if mValue is TJSONNumber then
  begin
    Result := TJSONNumber(mValue).AsInt;
  end;
end;

class function TDocumentCommands.Count(const AAnswer: TJSONObject; const AName: string): Integer;
var
  mValue: TJSONValue;
begin
  Result := 0;
  mValue := AAnswer.GetValue(AName);
  if mValue is TJSONArray then
  begin
    Result := TJSONArray(mValue).Count;
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Semantics.DocumentCommands', cTexts);

end.
