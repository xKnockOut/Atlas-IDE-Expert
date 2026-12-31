unit Atlas.IDE.Editor.Completion.TestSupport;

// Gemeinsame Hilfen der Vervollständigungs-Tests (Quellen, Zeitgrenzen): eine Senke, die Einträge aus beliebigen
// Threads sammelt.

interface

uses
  System.SyncObjs,
  System.Generics.Collections,
  Atlas.Plugin.Completion.Contract,
  Atlas.IDE.Editor.Completion.Contract;

type
  /// <summary>Sammelt Einträge aus beliebigen Threads und meldet Complete über ein Ereignis.</summary>
  TCollectingSink = class(TInterfacedObject, IAtlasCompletionSink)
  private
    FLock: TCriticalSection;
    FNames: TList<string>;
    FCompleted: Integer;
    FDone: TEvent;
    FIncomplete: Boolean;
    FSyntax: TAtlasSyntaxNotice;
  public
    constructor Create;
    destructor Destroy; override;
    procedure AddItems(const AItems: TAtlasCompletionItems);
    procedure MarkIncomplete;
    procedure MarkSyntax(const ANotice: TAtlasSyntaxNotice);
    procedure Complete;
    function WaitDone(ATimeoutMs: Cardinal): Boolean;
    function Names: string;
    function Completed: Integer;
    /// <summary>MarkIncomplete kam (gekürzte Liste).</summary>
    function Incomplete: Boolean;
    /// <summary>Der zuletzt gemeldete Hinweis bei unvollständigem Code; Default ohne.</summary>
    function Syntax: TAtlasSyntaxNotice;
  end;

/// <summary>Namen der Einträge, die AProvider für AContext liefert, sortiert und mit Komma getrennt; '' ohne
/// Einträge. Prüft, dass die Quelle innerhalb von 3 s genau einmal abschließt.</summary>
function QueryNames(const AProvider: IAtlasCompletionProvider; const AContext: TAtlasContext): string;

/// <summary>Namen der Einträge in der Reihenfolge AOrder, mit Komma getrennt; Gruppenköpfe als #.</summary>
function OrderNames(const AItems: TAtlasCompletionItems; const AOrder: TArray<Integer>): string;

implementation

uses
  System.SysUtils,
  System.Generics.Defaults,
  DUnitX.TestFramework,
  Atlas.IDE.Editor.Framework.CompletionList.Ranking;

{ TCollectingSink }

constructor TCollectingSink.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FNames := TList<string>.Create;
  FDone := TEvent.Create(nil, True, False, '');
end;

destructor TCollectingSink.Destroy;
begin
  FDone.Free;
  FNames.Free;
  FLock.Free;
  inherited;
end;

procedure TCollectingSink.AddItems(const AItems: TAtlasCompletionItems);
var
  mItem: TAtlasCompletionItem;
begin
  FLock.Enter;
  try
    for mItem in AItems do
    begin
      FNames.Add(mItem.Name);
    end;
  finally
    FLock.Leave;
  end;
end;

procedure TCollectingSink.MarkIncomplete;
begin
  FLock.Enter;
  try
    FIncomplete := True;
  finally
    FLock.Leave;
  end;
end;

procedure TCollectingSink.MarkSyntax(const ANotice: TAtlasSyntaxNotice);
begin
  FLock.Enter;
  try
    FSyntax := ANotice;
  finally
    FLock.Leave;
  end;
end;

function TCollectingSink.Incomplete: Boolean;
begin
  FLock.Enter;
  try
    Result := FIncomplete;
  finally
    FLock.Leave;
  end;
end;

function TCollectingSink.Syntax: TAtlasSyntaxNotice;
begin
  FLock.Enter;
  try
    Result := FSyntax;
  finally
    FLock.Leave;
  end;
end;

procedure TCollectingSink.Complete;
begin
  TInterlocked.Increment(FCompleted);
  FDone.SetEvent;
end;

function TCollectingSink.WaitDone(ATimeoutMs: Cardinal): Boolean;
begin
  Result := FDone.WaitFor(ATimeoutMs) = wrSignaled;
end;

function TCollectingSink.Names: string;
var
  mList: TArray<string>;
begin
  FLock.Enter;
  try
    mList := FNames.ToArray;
  finally
    FLock.Leave;
  end;
  TArray.Sort<string>(mList);
  Result := string.Join(',', mList);
end;

function TCollectingSink.Completed: Integer;
begin
  Result := TInterlocked.CompareExchange(FCompleted, 0, 0);
end;

function QueryNames(const AProvider: IAtlasCompletionProvider; const AContext: TAtlasContext): string;
var
  mSink: TCollectingSink;
  mSinkRef: IAtlasCompletionSink;
begin
  mSink := TCollectingSink.Create;
  mSinkRef := mSink;
  AProvider.Query(AContext, mSinkRef);
  Assert.IsTrue(mSink.WaitDone(3000), 'Complete kam nicht');
  Assert.AreEqual(1, mSink.Completed, 'genau einmal abgeschlossen');
  Result := mSink.Names;
end;

function OrderNames(const AItems: TAtlasCompletionItems; const AOrder: TArray<Integer>): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex in AOrder do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    if TAtlasRanking.IsHeader(mIndex) then
    begin
      Result := Result + '#';
    end
    else
    begin
      Result := Result + AItems[mIndex].Name;
    end;
  end;
end;

end.
