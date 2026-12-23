/// <summary>Ordnet die Teile zweier Zerlegungen (TStructuredParts) einander zu, für den Vergleich nach Klassen und
/// Methoden.</summary>
/// <remarks>
/// Zwei Durchgänge über TPartMatching: erst die Typen, dann alles andere unter dem neuen Namen seines Typs; so bleiben
/// die Methoden einer umbenannten Klasse gleich.
///
/// Zwischen verschiedenen Units (AAcross) ist die alte Seite, was in einer Unit entfernt ist, und die neue, was in den
/// anderen hinzukam. Dort gilt zusätzlich: Derselbe Name genügt bei halbwegs ähnlichem Rumpf auch in einer anderen
/// Klasse, außer bei Create und Destroy (die gibt es überall); Konstanten und Variablen brauchen denselben Wert, Felder
/// und Eigenschaften dieselbe Klasse.</remarks>
unit Atlas.Common.History.StructuredMatching;

interface

uses
  System.Generics.Collections,
  Atlas.Common.History.PartMatching,
  Atlas.Common.History.StructuredParts;

type
  /// <summary>Zuordnung der Teile zweier Stände.</summary>
  TStructuredMatching = class
  private type
    /// <summary>Durchgang der Zuordnung.</summary>
    TPass = record
      /// <summary>Typen; sonst alles andere.</summary>
      Types: Boolean;
      /// <summary>Auch nach ähnlichem Rumpf bzw. Inhalt.</summary>
      Bodies: Boolean;
      /// <summary>Nur Typen dieser Schachtelungstiefe, 0 außen; cAnyDepth = alle.</summary>
      Depth: Integer;
      /// <summary>Nimmt APart teil?</summary>
      function Takes(const APart: TStructuredPart): Boolean;
      /// <summary>Durchgang für die Typen der Tiefe ADepth.</summary>
      class function ForTypes(ABodies: Boolean; ADepth: Integer): TPass; static;
      /// <summary>Durchgang für alles außer Typen.</summary>
      class function ForOthers: TPass; static;
    end;
  private
    FOld: TArray<TStructuredPart>;
    FNew: TArray<TStructuredPart>;
    FAcross: Boolean;
    FMatches: TArray<TPartMatch>;
    FTaken: TArray<Boolean>;
    /// <summary>Alter Typ (OwnerKey) → neuer Typ (OwnerKey), nur bei anderem Namen.</summary>
    FRenamed: TDictionary<string, string>;
    /// <summary>Teil für TPartMatching; AOwnerKey ist sein Typ unter dem neuen Namen.</summary>
    function MatchPartOf(const APart: TStructuredPart; const AOwnerKey: string): TMatchPart;
    /// <summary>Ändert AItem zu APart so, wie es zwischen Units gilt.</summary>
    class procedure AdaptAcross(const APart: TStructuredPart; var AItem: TMatchPart); static;
    /// <summary>Teile von AParts, die an APass teilnehmen und noch frei sind; AIndexes: ihre Stellen.</summary>
    function FreeParts(const AParts: TArray<TStructuredPart>; const APass: TPass; AOld: Boolean;
      out AIndexes: TArray<Integer>): TArray<TMatchPart>;
    /// <summary>Ordnet zu, was APass nennt.</summary>
    procedure MatchKind(const APass: TPass);
    /// <summary>Ordnet Typen nach Schlüssel und Name zu, bis keine Umbenennung mehr dazukommt.</summary>
    procedure MatchNamedTypes;
    /// <summary>Ordnet die Typen der Tiefe ADepth nach ihrem Inhalt zu und merkt die umbenannten.</summary>
    procedure MatchSimilarTypes(ADepth: Integer);
    /// <summary>Ordnet alle Typen zu.</summary>
    procedure MatchTypes;
    /// <summary>Merkt zugeordnete Typen mit anderem Namen in FRenamed.</summary>
    procedure NoteRenamed;
  public
    /// <summary>Ordnet ANew den Teilen von AOld zu; AAcross: zwischen verschiedenen Units.</summary>
    constructor Create(const AOld, ANew: TArray<TStructuredPart>; AAcross: Boolean = False);
    destructor Destroy; override;
    /// <summary>OwnerKey des alten Stands unter dem neuen Namen seines Typs.</summary>
    function Translated(const AOwnerKey: string): string;
    /// <summary>Ordnet die noch freien Teile AOld und ANew nachträglich als umbenannt zu.</summary>
    procedure Pair(AOld, ANew: Integer);
    /// <summary>Je neuem Teil sein Gegenstück.</summary>
    property Matches: TArray<TPartMatch> read FMatches;
    /// <summary>Je altem Teil, ob er vergeben ist.</summary>
    property Taken: TArray<Boolean> read FTaken;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math;

const
  /// <summary>Durchgang über Typen jeder Schachtelungstiefe.</summary>
  cAnyDepth = -1;
  /// <summary>So ähnlich müssen Routinen mit demselben Namen in zwei Units mindestens sein.</summary>
  cSameNameSimilarity = 0.5;
  /// <summary>Namen, die fast jede Klasse hat: Hier entscheidet nur der Rumpf.</summary>
  cCommonNames: array[0..1] of string = ('create', 'destroy');

/// <summary>Schachtelungstiefe des Typs APart, 0 außen.</summary>
function DepthOf(const APart: TStructuredPart): Integer;
begin
  Result := APart.OwnerKey.CountChar('.');
end;

{ TStructuredMatching.TPass }

function TStructuredMatching.TPass.Takes(const APart: TStructuredPart): Boolean;
begin
  Result := ((APart.Kind = TStructuredPartKind.TypeDecl) = Types) and not APart.IsEmpty and
    ((Depth = cAnyDepth) or (DepthOf(APart) = Depth));
end;

class function TStructuredMatching.TPass.ForTypes(ABodies: Boolean; ADepth: Integer): TPass;
begin
  Result.Types := True;
  Result.Bodies := ABodies;
  Result.Depth := ADepth;
end;

class function TStructuredMatching.TPass.ForOthers: TPass;
begin
  Result.Types := False;
  Result.Bodies := True;
  Result.Depth := cAnyDepth;
end;

{ TStructuredMatching }

constructor TStructuredMatching.Create(const AOld, ANew: TArray<TStructuredPart>; AAcross: Boolean);
var
  mIndex: Integer;
begin
  inherited Create;
  FOld := AOld;
  FNew := ANew;
  FAcross := AAcross;
  SetLength(FTaken, Length(AOld));
  SetLength(FMatches, Length(ANew));
  for mIndex := 0 to High(FMatches) do
  begin
    FMatches[mIndex].Old := -1;
  end;
  FRenamed := TDictionary<string, string>.Create;
  MatchTypes;
  MatchKind(TPass.ForOthers);
end;

destructor TStructuredMatching.Destroy;
begin
  FRenamed.Free;
  inherited Destroy;
end;

function TStructuredMatching.Translated(const AOwnerKey: string): string;
var
  mPrefix, mNew: string;
  mDot: Integer;
begin
  // Der längste umbenannte Anfang zählt: TOut.TIn steht unter TNeu.TIn, wenn nur TOut umbenannt ist.
  mPrefix := AOwnerKey;
  while mPrefix <> '' do
  begin
    if FRenamed.TryGetValue(mPrefix, mNew) then
    begin
      Exit(mNew + AOwnerKey.Substring(Length(mPrefix)));
    end;
    mDot := mPrefix.LastIndexOf('.');
    if mDot < 0 then
    begin
      Break;
    end;
    mPrefix := mPrefix.Substring(0, mDot);
  end;
  Result := AOwnerKey;
end;

function TStructuredMatching.MatchPartOf(const APart: TStructuredPart; const AOwnerKey: string): TMatchPart;
var
  mScope: string;
begin
  Result := Default(TMatchPart);
  Result.Key := APart.KeyIn(AOwnerKey);
  Result.Group := Ord(APart.Kind);
  Result.Body := APart.Content;
  Result.ShortName := APart.ShortName;
  if APart.ShortName <> '' then
  begin
    mScope := AOwnerKey;
    if APart.Kind = TStructuredPartKind.TypeDecl then
    begin
      // Der eigene Name steht bei Typen schon im Schlüssel; hier zählt der Typ darum.
      mScope := AOwnerKey.Substring(0, AOwnerKey.LastIndexOf('.') + 1);
    end;
    Result.Name := Format('%d|%s|%s', [Ord(APart.Kind), mScope, APart.ShortName]);
  end;
  if FAcross then
  begin
    AdaptAcross(APart, Result);
  end;
end;

class procedure TStructuredMatching.AdaptAcross(const APart: TStructuredPart; var AItem: TMatchPart);
begin
  case APart.Kind of
    TStructuredPartKind.Routine:
      begin
        AItem.ShortName := APart.Key;
        AItem.Tail := APart.AfterName;
        if not MatchStr(APart.DeclaredName, cCommonNames) then
        begin
          AItem.NameSimilarity := cSameNameSimilarity;
        end;
      end;
    TStructuredPartKind.Value:
      begin
        AItem.Key := '';
        AItem.ShortName := APart.Key;
        AItem.Tail := APart.AfterName;
      end;
  else
    ; // Typen wie innerhalb einer Unit; Felder und Eigenschaften nur nach dem Schlüssel samt Klasse.
  end;
end;

function TStructuredMatching.FreeParts(const AParts: TArray<TStructuredPart>; const APass: TPass; AOld: Boolean;
  out AIndexes: TArray<Integer>): TArray<TMatchPart>;
var
  mIndex, mCount: Integer;
  mOwnerKey: string;
  mTaken: Boolean;
begin
  Result := nil;
  AIndexes := nil;
  SetLength(Result, Length(AParts));
  SetLength(AIndexes, Length(AParts));
  mCount := 0;
  for mIndex := 0 to High(AParts) do
  begin
    mOwnerKey := AParts[mIndex].OwnerKey;
    if AOld then
    begin
      mOwnerKey := Translated(mOwnerKey);
      mTaken := FTaken[mIndex];
    end
    else
    begin
      mTaken := FMatches[mIndex].Old >= 0;
    end;
    if not mTaken and APass.Takes(AParts[mIndex]) then
    begin
      Result[mCount] := MatchPartOf(AParts[mIndex], mOwnerKey);
      AIndexes[mCount] := mIndex;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
  SetLength(AIndexes, mCount);
end;

procedure TStructuredMatching.MatchKind(const APass: TPass);
var
  mOldParts, mNewParts: TArray<TMatchPart>;
  mOldIndexes, mNewIndexes: TArray<Integer>;
  mFound: TArray<TPartMatch>;
  mIndex: Integer;
begin
  mOldParts := FreeParts(FOld, APass, True, mOldIndexes);
  mNewParts := FreeParts(FNew, APass, False, mNewIndexes);
  mFound := TPartMatching.Match(mOldParts, mNewParts, APass.Bodies);
  for mIndex := 0 to High(mFound) do
  begin
    if mFound[mIndex].Old >= 0 then
    begin
      FMatches[mNewIndexes[mIndex]].Old := mOldIndexes[mFound[mIndex].Old];
      FMatches[mNewIndexes[mIndex]].Similarity := mFound[mIndex].Similarity;
      FTaken[mOldIndexes[mFound[mIndex].Old]] := True;
    end;
  end;
end;

procedure TStructuredMatching.NoteRenamed;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FNew) do
  begin
    if (FMatches[mIndex].Old >= 0) and (FOld[FMatches[mIndex].Old].OwnerKey <> FNew[mIndex].OwnerKey) then
    begin
      FRenamed.AddOrSetValue(FOld[FMatches[mIndex].Old].OwnerKey, FNew[mIndex].OwnerKey);
    end;
  end;
end;

procedure TStructuredMatching.MatchNamedTypes;
var
  mBefore: Integer;
begin
  // Jeder umbenannte Typ gibt den Typen darin neue Namen: wiederholen, bis keiner mehr dazukommt.
  repeat
    mBefore := FRenamed.Count;
    MatchKind(TPass.ForTypes(False, cAnyDepth));
    NoteRenamed;
  until FRenamed.Count = mBefore;
end;

procedure TStructuredMatching.MatchSimilarTypes(ADepth: Integer);
begin
  MatchKind(TPass.ForTypes(True, ADepth));
  NoteRenamed;
  MatchNamedTypes;
end;

procedure TStructuredMatching.MatchTypes;
var
  mPart: TStructuredPart;
  mDepth, mDeepest: Integer;
begin
  mDeepest := 0;
  for mPart in FNew do
  begin
    if mPart.Kind = TStructuredPartKind.TypeDecl then
    begin
      mDeepest := Max(mDeepest, DepthOf(mPart));
    end;
  end;
  MatchNamedTypes;
  // Von außen nach innen: Erst der neue Name des äußeren Typs sagt, wie die inneren heißen. Verglichen nach Inhalt
  // tauschten gleich gebaute ihre Gegenstücke.
  for mDepth := 0 to mDeepest do
  begin
    MatchSimilarTypes(mDepth);
  end;
  MatchSimilarTypes(cAnyDepth);
end;

procedure TStructuredMatching.Pair(AOld, ANew: Integer);
begin
  FMatches[ANew].Old := AOld;
  FMatches[ANew].Similarity := 1;
  FTaken[AOld] := True;
end;

end.
