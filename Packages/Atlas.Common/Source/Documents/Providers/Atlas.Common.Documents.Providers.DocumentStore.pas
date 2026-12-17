/// <summary>Threadsicherer Speicher der geöffneten Dokumente mit Benachrichtigung bei Änderungen.</summary>
/// <remarks>
/// Speicher der geöffneten Dokumente. Ändern ist für den Thread der
/// Nachrichtenschleife gedacht, Lesen (TryGet, Documents) geht aus jedem Thread.
/// Listener werden außerhalb der Sperre aufgerufen.
///
/// Schlüssel ist TDocumentUris.Key: verschiedene Schreibweisen derselben Datei
/// (c%3A/C:, Umlaute kodiert oder nicht, Groß-/Kleinschreibung) führen zum
/// selben Dokument. Das Dokument behält die URI, mit der der Client es öffnete.</remarks>
unit Atlas.Common.Documents.Providers.DocumentStore;

interface

uses
  System.SysUtils,
  System.SyncObjs,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.Uris;

type
  TDocumentStore = class(TInterfacedObject, IDocumentStore)
  private
    FLock: TCriticalSection;
    FDocuments: TDictionary<string, ITextDocument>;
    FListeners: TList<TDocumentListener>;
    FCanonicalize: TPathCanonicalizer;
    // URI → Schlüssel; spart den Plattenzugriff des Canonicalizers je Änderung.
    FKeys: TDictionary<string, string>;
    /// <summary>Schlüssel des Dokuments zu AUri (TDocumentUris.Key); einmal berechnet und je URI gemerkt, damit nicht
    /// jede Änderung die Platte fragt.</summary>
    function KeyOf(const AUri: string): string;
    /// <summary>Ruft alle angemeldeten Listener mit einer Kopie der Liste außerhalb der Sperre auf.</summary>
    procedure Notify(AKind: TDocumentEventKind; const ADocument: ITextDocument);
    /// <summary>Entfernt das Dokument zu AUri aus dem Speicher und liefert es; False, wenn es nicht offen
    /// war.</summary>
    function Take(const AUri: string; out ADocument: ITextDocument): Boolean;
  public
    /// <summary>Speicher ohne Auflösung von Symlinks und Junctions: Schlüssel nur aus der Schreibweise der
    /// URI.</summary>
    constructor Create; overload;
    /// <summary>Mit Auflösung von Symlinks und Junctions für die Schlüssel.</summary>
    constructor Create(const ACanonicalize: TPathCanonicalizer); overload;
    destructor Destroy; override;
    { IDocumentStore }
    /// <inheritdoc/>
    function Open(const AUri, ALanguageId: string; AVersion: Integer; const AText: string): ITextDocument;
    /// <inheritdoc/>
    function Change(const AUri: string; AVersion: Integer; const AChanges: TArray<TTextChange>): ITextDocument;
    /// <inheritdoc/>
    procedure Save(const AUri: string);
    /// <inheritdoc/>
    procedure Close(const AUri: string);
    /// <inheritdoc/>
    function TryGet(const AUri: string; out ADocument: ITextDocument): Boolean;
    /// <inheritdoc/>
    function Documents: TArray<ITextDocument>;
    /// <inheritdoc/>
    procedure Subscribe(const AListener: TDocumentListener);
  end;

implementation

uses
  Atlas.Common.Documents.TextDocument,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TDocumentStoreText = (DocumentIsNotOpen);

const
  cTexts: array[TDocumentStoreText] of TAtlasText = (
    (De: 'Dokument ist nicht geöffnet: %s'; En: 'Document is not open: %s'));

{$SCOPEDENUMS OFF}

{ TDocumentStore }

constructor TDocumentStore.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FDocuments := TDictionary<string, ITextDocument>.Create;
  FListeners := TList<TDocumentListener>.Create;
  FKeys := TDictionary<string, string>.Create;
end;

constructor TDocumentStore.Create(const ACanonicalize: TPathCanonicalizer);
begin
  Create;
  FCanonicalize := ACanonicalize;
end;

destructor TDocumentStore.Destroy;
begin
  FKeys.Free;
  FListeners.Free;
  FDocuments.Free;
  FLock.Free;
  inherited;
end;

function TDocumentStore.KeyOf(const AUri: string): string;
var
  mFound: Boolean;
begin
  FLock.Enter;
  try
    mFound := FKeys.TryGetValue(AUri, Result);
  finally
    FLock.Leave;
  end;
  if mFound then
  begin
    Exit;
  end;
  Result := TDocumentUris.Key(AUri, FCanonicalize);
  FLock.Enter;
  try
    FKeys.AddOrSetValue(AUri, Result);
  finally
    FLock.Leave;
  end;
end;

procedure TDocumentStore.Notify(AKind: TDocumentEventKind; const ADocument: ITextDocument);
var
  mListeners: TArray<TDocumentListener>;
  mListener: TDocumentListener;
begin
  FLock.Enter;
  try
    mListeners := FListeners.ToArray;
  finally
    FLock.Leave;
  end;
  for mListener in mListeners do
  begin
    mListener(AKind, ADocument);
  end;
end;

function TDocumentStore.Take(const AUri: string; out ADocument: ITextDocument): Boolean;
var
  mKey: string;
begin
  mKey := KeyOf(AUri);
  FLock.Enter;
  try
    Result := FDocuments.TryGetValue(mKey, ADocument);
    if Result then
    begin
      FDocuments.Remove(mKey);
      FKeys.Remove(AUri);
    end;
  finally
    FLock.Leave;
  end;
end;

function TDocumentStore.Open(const AUri, ALanguageId: string; AVersion: Integer;
  const AText: string): ITextDocument;
var
  mKey: string;
begin
  mKey := KeyOf(AUri);
  Result := TTextDocument.Create(AUri, ALanguageId, AVersion, AText);
  FLock.Enter;
  try
    FDocuments.AddOrSetValue(mKey, Result);
  finally
    FLock.Leave;
  end;
  Notify(TDocumentEventKind.Opened, Result);
end;

function TDocumentStore.Change(const AUri: string; AVersion: Integer;
  const AChanges: TArray<TTextChange>): ITextDocument;
var
  mCurrent: ITextDocument;
  mKey: string;
begin
  if not TryGet(AUri, mCurrent) then
  begin
    raise EDocumentError.CreateFmt(cTexts[TDocumentStoreText.DocumentIsNotOpen].Text, [AUri]);
  end;
  mKey := KeyOf(AUri);
  Result := mCurrent.ApplyChanges(AChanges, AVersion);
  FLock.Enter;
  try
    FDocuments.AddOrSetValue(mKey, Result);
  finally
    FLock.Leave;
  end;
  Notify(TDocumentEventKind.Changed, Result);
end;

procedure TDocumentStore.Save(const AUri: string);
var
  mDocument: ITextDocument;
begin
  if TryGet(AUri, mDocument) then
  begin
    Notify(TDocumentEventKind.Saved, mDocument);
  end;
end;

procedure TDocumentStore.Close(const AUri: string);
var
  mDocument: ITextDocument;
begin
  if Take(AUri, mDocument) then
  begin
    Notify(TDocumentEventKind.Closed, mDocument);
  end;
end;

function TDocumentStore.TryGet(const AUri: string; out ADocument: ITextDocument): Boolean;
var
  mKey: string;
begin
  mKey := KeyOf(AUri);
  FLock.Enter;
  try
    Result := FDocuments.TryGetValue(mKey, ADocument);
  finally
    FLock.Leave;
  end;
end;

function TDocumentStore.Documents: TArray<ITextDocument>;
begin
  FLock.Enter;
  try
    Result := FDocuments.Values.ToArray;
  finally
    FLock.Leave;
  end;
end;

procedure TDocumentStore.Subscribe(const AListener: TDocumentListener);
begin
  FLock.Enter;
  try
    FListeners.Add(AListener);
  finally
    FLock.Leave;
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Documents.Providers.DocumentStore', cTexts);

end.
