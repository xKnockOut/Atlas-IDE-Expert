/// <summary>Gegenstück neben dem Editor ohne IDE und VCL: Routine am Cursor, ihr Gegenstück und wann es neu zu holen
/// ist.</summary>
/// <remarks>
/// Gegenstück neben dem Editor (#2564), Kern ohne IDE und VCL:
/// - SpotAt sucht in der Gliederung (TAtlasIdeOutlineCache, dieselbe wie
///   Brotkrumen und Gliederungsfenster) die Routine am Cursor und ihr
///   Gegenstück: Deklaration und Rumpf verbindet schon die Gliederung
///   (Body bzw. Declaration, Überladungen in Reihenfolge). Lokale Routinen
///   zählen zu ihrer äußeren Routine. So fragt das Folgen nie den Server.
/// - Content baut die Zeilen der Ansicht: Steht der Cursor in der
///   Deklaration, den Rumpf; steht er im Rumpf, die Deklaration samt
///   ///-Kommentaren und Attributen (TAtlasPeek.DeclarationStart). Ohne
///   Rumpf (abstract, Interface, external) bzw. ohne eigene Deklaration
///   (Routine nur in implementation) steht ein Hinweis statt Code.
/// - TAtlasCounterpartFollow entprellt: Erst wenn dieselbe Stelle DelayMs
///   lang am Cursor steht und sich vom Gezeigten unterscheidet, ist ein neuer
///   Inhalt fällig. Tippen in derselben Methode ändert die Stelle nicht.</remarks>
unit Atlas.IDE.Base.Peek.Hosting.Counterpart;

interface

uses
  Atlas.Plugin.Outline.Contract,
  Atlas.IDE.Base.Peek.Hosting.Model;

type
{$SCOPEDENUMS ON}
  /// <summary>Wo der Cursor steht: außerhalb einer Routine, in ihrer Deklaration oder in ihrem Rumpf.</summary>
  TAtlasCounterpartSide = (None, Declaration, Body);
  /// <summary>Was die Ansicht zeigt: Code, Hinweis „kein Rumpf“ oder Hinweis „keine eigene Deklaration“.</summary>
  TAtlasCounterpartKind = (Code, NoBody, NoDeclaration);
{$SCOPEDENUMS OFF}

  /// <summary>Routine am Cursor: Seite und Knoten der Gliederung (-1 ohne).</summary>
  TAtlasCounterpartSpot = record
    Side: TAtlasCounterpartSide;
    Declaration: Integer;
    Body: Integer;
    /// <summary>Stelle für die Entprellung: gleich, solange der Cursor in derselben Seite derselben Routine
    /// bleibt; leer außerhalb einer Routine.</summary>
    function Key: string;
  end;

  /// <summary>Inhalt der Ansicht für eine Stelle.</summary>
  TAtlasCounterpartContent = record
    Kind: TAtlasCounterpartKind;
    /// <summary>Gezeigte Seite: Body, wenn der Cursor in der Deklaration steht, sonst Declaration.</summary>
    Shows: TAtlasCounterpartSide;
    /// <summary>Name der Routine (aus der Gliederung).</summary>
    Name: string;
    Rows: TArray<TAtlasPeekRow>;
    /// <summary>Ziel des Doppelklicks: Name des Gegenstücks; leer bei Hinweisen.</summary>
    Place: TAtlasPeekPlace;
  end;

  TAtlasCounterpart = class
  public
    /// <summary>Routine an der Stelle (0-basiert) und ihr Gegenstück; Side None außerhalb einer Routine.</summary>
    class function SpotAt(const ANodes: TAtlasOutlineNodes; ALine, ACharacter: Integer): TAtlasCounterpartSpot;
      static;
    /// <summary>Zeilen des Gegenstücks zu ASpot aus ALines (Text, zu dem ANodes gehören); Side None
    /// vorausgesetzt nicht.</summary>
    class function Content(const ASpot: TAtlasCounterpartSpot; const ANodes: TAtlasOutlineNodes;
      const AFileName: string; const ALines: TArray<string>; ATabWidth: Integer): TAtlasCounterpartContent; static;
  end;

  /// <summary>Entprellung des Folgens: neuer Inhalt erst, wenn die Stelle eine Weile steht.</summary>
  TAtlasCounterpartFollow = record
  public const
    cDelayMs = 250;
  private
    FPending: string;
    FPendingSince: UInt64;
    FShown: string;
  public
    /// <summary>Ist für AKey (zur Zeit ANow, ms) ein neuer Inhalt fällig? True höchstens einmal je Stelle; danach
    /// gilt AKey als gezeigt. Leere Stellen sind nie fällig.</summary>
    function Due(const AKey: string; ANow: UInt64): Boolean;
    /// <summary>Gezeigtes vergessen: die nächste Stelle ist nach der Wartezeit fällig, auch die alte.</summary>
    procedure Reset;
    /// <summary>Zuletzt gezeigte Stelle.</summary>
    property Shown: string read FShown;
  end;

implementation

uses
  System.SysUtils,
  System.Math;

function IsRoutine(const ANode: TAtlasOutlineNode): Boolean;
begin
  Result := ANode.Category in [TAtlasOutlineCategory.Method, TAtlasOutlineCategory.Routine];
end;

function Contains(const ANode: TAtlasOutlineNode; ALine, ACharacter: Integer): Boolean;
begin
  Result := ((ALine > ANode.StartLine) or ((ALine = ANode.StartLine) and (ACharacter >= ANode.StartCharacter))) and
    ((ALine < ANode.EndLine) or ((ALine = ANode.EndLine) and (ACharacter <= ANode.EndCharacter)));
end;

/// <summary>Routine, die nur in implementation (bzw. im Programm) steht: ihr Knoten ist der Rumpf.</summary>
function IsBodyOnly(const ANodes: TAtlasOutlineNodes; ANode: Integer): Boolean;
var
  mParent: Integer;
begin
  Result := ANodes[ANode].Category = TAtlasOutlineCategory.Routine;
  mParent := ANodes[ANode].Parent;
  if Result and (mParent >= 0) then
  begin
    Result := not SameText(ANodes[mParent].Name, 'interface');
  end;
end;

/// <summary>Kurzer Name: „TFoo.Bar“ → Bar.</summary>
function ShortName(const AName: string): string;
begin
  Result := Copy(AName, LastDelimiter('.', AName) + 1, MaxInt);
end;

{ TAtlasCounterpartSpot }

function TAtlasCounterpartSpot.Key: string;
begin
  Result := '';
  if Side <> TAtlasCounterpartSide.None then
  begin
    Result := Format('%d:%d:%d', [Ord(Side), Declaration, Body]);
  end;
end;

{ TAtlasCounterpart }

class function TAtlasCounterpart.SpotAt(const ANodes: TAtlasOutlineNodes; ALine, ACharacter: Integer):
  TAtlasCounterpartSpot;
var
  mIndex, mBest: Integer;
begin
  Result.Side := TAtlasCounterpartSide.None;
  Result.Declaration := -1;
  Result.Body := -1;
  // Innerster Knoten: der späteste, der die Stelle enthält (Kinder stehen hinter ihren Eltern).
  mBest := -1;
  for mIndex := 0 to High(ANodes) do
  begin
    if (ANodes[mIndex].Category <> TAtlasOutlineCategory.Section) and Contains(ANodes[mIndex], ALine, ACharacter) then
    begin
      mBest := mIndex;
    end;
  end;
  // Lokale Routinen und alles im Rumpf gehören zur äußeren Routine.
  while (mBest >= 0) and ANodes[mBest].InBody do
  begin
    mBest := ANodes[mBest].Parent;
  end;
  if (mBest < 0) or not IsRoutine(ANodes[mBest]) then
  begin
    Exit;
  end;
  if ANodes[mBest].Declaration >= 0 then
  begin
    Result.Side := TAtlasCounterpartSide.Body;
    Result.Body := mBest;
    Result.Declaration := ANodes[mBest].Declaration;
  end
  else if (ANodes[mBest].Body < 0) and IsBodyOnly(ANodes, mBest) then
  begin
    Result.Side := TAtlasCounterpartSide.Body;
    Result.Body := mBest;
  end
  else
  begin
    Result.Side := TAtlasCounterpartSide.Declaration;
    Result.Declaration := mBest;
    Result.Body := ANodes[mBest].Body;
  end;
end;

/// <summary>Codezeilen AFirst..ALast (begrenzt auf die Zeilen und cMaxBlockLines), Name auf der Zeile von APlace
/// markiert.</summary>
function BlockRows(const AFileName: string; const ALines: TArray<string>; AFirst, ALast, ATabWidth: Integer;
  const APlace: TAtlasPeekPlace): TArray<TAtlasPeekRow>;
var
  mLine, mLast: Integer;
begin
  Result := nil;
  mLast := Min(Min(ALast, High(ALines)), AFirst + TAtlasPeek.cMaxBlockLines - 1);
  if (AFirst < 0) or (AFirst > mLast) then
  begin
    Exit;
  end;
  SetLength(Result, mLast - AFirst + 1);
  for mLine := AFirst to mLast do
  begin
    Result[mLine - AFirst] := TAtlasPeek.CodeRow(AFileName, ALines, mLine, ATabWidth, APlace, True);
  end;
end;

class function TAtlasCounterpart.Content(const ASpot: TAtlasCounterpartSpot; const ANodes: TAtlasOutlineNodes;
  const AFileName: string; const ALines: TArray<string>; ATabWidth: Integer): TAtlasCounterpartContent;
var
  mNode: TAtlasOutlineNode;
  mFirst, mLast: Integer;
begin
  Result := Default(TAtlasCounterpartContent);
  Result.Kind := TAtlasCounterpartKind.Code;
  if ASpot.Side = TAtlasCounterpartSide.Declaration then
  begin
    Result.Shows := TAtlasCounterpartSide.Body;
    Result.Name := ShortName(ANodes[ASpot.Declaration].Name);
    if ASpot.Body < 0 then
    begin
      Result.Kind := TAtlasCounterpartKind.NoBody;
      Exit;
    end;
    mNode := ANodes[ASpot.Body];
    Result.Place := TAtlasPeekPlace.Create(AFileName, mNode.NameLine, mNode.NameCharacter);
    mFirst := TAtlasPeek.DeclarationStart(ALines, mNode.StartLine);
    mLast := TAtlasPeek.BodyEnd(ALines, mNode.StartLine);
  end
  else
  begin
    Result.Shows := TAtlasCounterpartSide.Declaration;
    Result.Name := ShortName(ANodes[ASpot.Body].Name);
    if ASpot.Declaration < 0 then
    begin
      Result.Kind := TAtlasCounterpartKind.NoDeclaration;
      Exit;
    end;
    mNode := ANodes[ASpot.Declaration];
    Result.Place := TAtlasPeekPlace.Create(AFileName, mNode.NameLine, mNode.NameCharacter);
    mFirst := TAtlasPeek.DeclarationStart(ALines, mNode.StartLine);
    mLast := TAtlasPeek.DeclarationEnd(ALines, mNode.StartLine);
  end;
  Result.Rows := BlockRows(AFileName, ALines, mFirst, mLast, ATabWidth, Result.Place);
end;

{ TAtlasCounterpartFollow }

function TAtlasCounterpartFollow.Due(const AKey: string; ANow: UInt64): Boolean;
begin
  Result := False;
  if AKey <> FPending then
  begin
    FPending := AKey;
    FPendingSince := ANow;
  end;
  if (AKey = '') or (AKey = FShown) or (ANow - FPendingSince < cDelayMs) then
  begin
    Exit;
  end;
  FShown := AKey;
  Result := True;
end;

procedure TAtlasCounterpartFollow.Reset;
begin
  FShown := '';
end;

end.
