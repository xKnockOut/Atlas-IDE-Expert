/// <summary>Mitglied in der Klassendeklaration umordnen: die Deklaration wandert samt Doku, Attributen und
/// Kommentarzeilen.</summary>
/// <remarks>
/// Mitglied in der Klassendeklaration umordnen (#2373, Ziehen in der
/// Gliederung):
/// - Die Deklaration wandert samt Doku, Attributen und Kommentarzeilen direkt
///   darüber (ohne Leerzeile) vor bzw. hinter ein anderes Mitglied derselben
///   Klasse. Liegt das Ziel in einem anderen Sichtbarkeitsabschnitt, gilt dort
///   dessen Sichtbarkeit.
/// - Der Rumpf folgt nach editor.methodPlacement wie beim Einsetzen neuer
///   Rümpfe (TMethodOrder.PlaceNew), nur für dieses Mitglied; Rümpfe in Regionen
///   oder {$IF…}-Zweigen bleiben stehen. Mit DeclarationOnly bleibt er, wo er
///   ist.
/// - Liegt das Ziel in einem anderen Typ, meldet Plan, ob dieser in der Unit
///   Vorfahr („up“) oder Nachfahr („down“) ist; das Verschieben dorthin ist
///   „Mitglied verschieben“ (#675). Sonst lehnt Plan mit Grund ab.
/// - Mitglieder, die sich eine Zeile mit einem anderen teilen, bleiben stehen.</remarks>
unit Editing.Internals.ReorderMember;

interface

uses
  Atlas.Common.Pascal.SyntaxTree,
  Editing.Internals.MethodOrder;

type
  TReorderMemberRequest = record
    /// <summary>Zeile (0-basiert) in der Deklaration des verschobenen Mitglieds.</summary>
    SourceLine: Integer;
    /// <summary>Zeile (0-basiert) in der Deklaration des Mitglieds, vor bzw. hinter das es kommt.</summary>
    TargetLine: Integer;
    /// <summary>Hinter das Ziel statt davor.</summary>
    After: Boolean;
    /// <summary>Nur die Deklaration, der Rumpf bleibt stehen.</summary>
    DeclarationOnly: Boolean;
    /// <summary>Ordnung der Rümpfe (editor.methodPlacement); Off: der Rumpf bleibt stehen.</summary>
    Options: TMethodOrderOptions;
  end;

  TReorderMemberResult = record
    /// <summary>Text nach dem Umordnen; '' bei MoveDirection.</summary>
    NewText: string;
    Name: string;
    TargetName: string;
    /// <summary>„up“ bzw. „down“, wenn das Ziel ein Vorfahr bzw. Nachfahr in der Unit ist; sonst ''.</summary>
    MoveDirection: string;
    /// <summary>Sichtbarkeit vorher und nachher („private“ …).</summary>
    OldVisibility: string;
    NewVisibility: string;
    /// <summary>Der Rumpf ist mitgewandert.</summary>
    BodyMoved: Boolean;
    /// <summary>True, wenn das Mitglied dabei in einen anderen Sichtbarkeitsabschnitt kommt.</summary>
    function VisibilityChanged: Boolean;
  end;

  TReorderMember = class
  public
    /// <summary>Plant das Umordnen; False mit Grund AReason, wenn es nicht geht oder nichts zu tun ist.</summary>
    class function Plan(ATree: TSyntaxTree; const AText: string; const ARequest: TReorderMemberRequest;
      out AResult: TReorderMemberResult; out AReason: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.Lines,
  Atlas.Common.Pascal.ClassLayout,
  Atlas.Common.Pascal.ClassLayout.Edits,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Documents.TextChanges,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TReorderMemberText = (NoMember, NoTarget, SameMember, SharedLine, OtherType);

const
  cTexts: array[TReorderMemberText] of TAtlasText = (
    (De: 'Hier steht kein Mitglied einer Klasse.'; En: 'There is no class member here.'),
    (De: 'Am Ziel steht kein Mitglied einer Klasse.'; En: 'There is no class member at the target.'),
    (De: '%s steht schon dort.'; En: '%s is already there.'),
    (De: '%s teilt sich eine Zeile mit einem anderen Mitglied.'; En: '%s shares a line with another member.'),
    (De: '%s ist weder Vorfahr noch Nachfahr von %s.'; En: '%s is neither an ancestor nor a descendant of %s.'));

{$SCOPEDENUMS OFF}

const
  cUp = 'up';
  cDown = 'down';

{ TReorderMemberResult }

function TReorderMemberResult.VisibilityChanged: Boolean;
begin
  Result := OldVisibility <> NewVisibility;
end;

/// <summary>True, wenn ALine nur aus einem Kommentar besteht (//, { } oder (* *)), ohne Compiler-Direktive.
/// </summary>
function IsCommentLine(const ALine: string): Boolean;
var
  mText: string;
begin
  mText := Trim(ALine);
  Result := StartsStr('//', mText) or ((StartsStr('{', mText) and not StartsStr('{$', mText)) and
    EndsStr('}', mText)) or (StartsStr('(*', mText) and not StartsStr('(*$', mText) and EndsStr('*)', mText));
end;

/// <summary>Erste Zeile des Mitglieds AIndex samt Kommentarzeilen direkt darüber.</summary>
function BlockStart(ALayout: TClassLayout; const ALines: TArray<string>; AIndex: Integer): Integer;
begin
  Result := ALayout.Members[AIndex].FirstLine;
  while (Result > ALayout.HeaderLine + 1) and IsCommentLine(TTextLines.LineAt(ALines, Result - 1)) do
  begin
    Dec(Result);
  end;
end;

/// <summary>Teilt das Mitglied AIndex eine seiner Zeilen AFirst..ALast mit einem anderen (außer Feldgruppen)?
/// </summary>
function SharesLine(ALayout: TClassLayout; AIndex, AFirst, ALast: Integer): Boolean;
var
  mIndex: Integer;
  mMember: TClassMember;
begin
  for mIndex := 0 to High(ALayout.Members) do
  begin
    mMember := ALayout.Members[mIndex];
    if (mIndex <> AIndex) and (mMember.Node <> ALayout.Members[AIndex].Node) and
      (mMember.LastLine >= AFirst) and (mMember.FirstLine <= ALast) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Vorfahrenkette der Klasse ADecl in der Unit (erster Eintrag der Vorfahrenliste je Stufe).</summary>
function ChainOf(ATree: TSyntaxTree; const AText: string; ADecl: TSyntaxNode): TArray<string>;
var
  mLayout: TClassLayout;
  mName: string;
begin
  Result := nil;
  while ADecl <> nil do
  begin
    mLayout := TClassLayout.Read(ATree, AText, ADecl);
    try
      mName := '';
      if mLayout.Ancestors <> nil then
      begin
        mName := mLayout.Ancestors[0];
      end;
    finally
      mLayout.Free;
    end;
    if (mName = '') or (IndexText(mName, Result) >= 0) then
    begin
      Exit;
    end;
    Result := Result + [mName];
    ADecl := TClassLayout.DeclNamed(ATree, mName);
  end;
end;

/// <summary>Richtung zum Typ ATarget, wenn er Vorfahr („up“) oder Nachfahr („down“) von ASource ist; sonst ''.
/// </summary>
function DirectionTo(ATree: TSyntaxTree; const AText: string; ASource, ATarget: TClassLayout): string;
begin
  Result := '';
  if IndexText(ATarget.Name, ChainOf(ATree, AText, ASource.Decl)) >= 0 then
  begin
    Result := cUp;
  end
  else if IndexText(ASource.Name, ChainOf(ATree, AText, ATarget.Decl)) >= 0 then
  begin
    Result := cDown;
  end;
end;

/// <summary>Zeilen ALines mit dem Block AFirst..ALast vor die Zeile AInsert verschoben.</summary>
function MoveLines(const ALines: TArray<string>; AFirst, ALast, AInsert: Integer): TArray<string>;
var
  mBlock, mRest: TArray<string>;
begin
  mBlock := Copy(ALines, AFirst, ALast - AFirst + 1);
  mRest := TTextLines.ReplaceRange(ALines, AFirst, ALast - AFirst + 1, nil);
  if AInsert > ALast then
  begin
    Dec(AInsert, ALast - AFirst + 1);
  end;
  Result := TTextLines.ReplaceRange(mRest, AInsert, 0, mBlock);
end;

/// <summary>Rumpf (Zeilen ABodyFirst..ABodyLast) in AText nach AOptions an seine Stelle; AText unverändert, wenn
/// er schon passt oder stehen bleibt.</summary>
function PlaceBody(const AText: string; ABodyFirst, ABodyLast: Integer; const AOptions: TMethodOrderOptions;
  out AMoved: Boolean): string;
var
  mLines: TArray<string>;
  mBreak, mBefore: string;
  mTree: TSyntaxTree;
  mOrder: TMethodOrderResult;
begin
  // Vorher ohne den Rumpf: PlaceNew hält ihn für neu und setzt nur ihn.
  mLines := TTextLines.SplitLines(AText, mBreak);
  mBefore := TTextLines.JoinLines(TTextLines.ReplaceRange(mLines, ABodyFirst, ABodyLast - ABodyFirst + 1, nil),
    mBreak);
  mTree := TSyntaxTreeCache.Parse(AText);
  try
    mOrder := TMethodOrder.PlaceNew(mTree, AText, mBefore, AOptions);
  finally
    mTree.Free;
  end;
  AMoved := mOrder.Edits <> nil;
  Result := AText;
  if AMoved then
  begin
    Result := TTextChanges.Apply(AText, mOrder.Edits);
  end;
end;

/// <summary>Ziel in derselben Klasse wie ASource; False mit Grund bzw. mit AResult.MoveDirection bei einem
/// anderen Typ.</summary>
function TargetIn(ATree: TSyntaxTree; const AText: string; ASource: TClassLayout; ATargetLine: Integer;
  var AResult: TReorderMemberResult; out ATarget: Integer; out AReason: string): Boolean;
var
  mDecl: TSyntaxNode;
  mOther: TClassLayout;
begin
  Result := False;
  ATarget := -1;
  AReason := '';
  mDecl := TClassLayout.DeclAt(ATree, ATargetLine, True);
  if mDecl = nil then
  begin
    AReason := cTexts[TReorderMemberText.NoTarget].Text;
    Exit;
  end;
  if mDecl <> ASource.Decl then
  begin
    mOther := TClassLayout.Read(ATree, AText, mDecl);
    try
      AResult.TargetName := mOther.Name;
      AResult.MoveDirection := DirectionTo(ATree, AText, ASource, mOther);
      if AResult.MoveDirection = '' then
      begin
        AReason := cTexts[TReorderMemberText.OtherType].Fmt([mOther.Name, ASource.Name]);
      end;
    finally
      mOther.Free;
    end;
    Exit;
  end;
  ATarget := ASource.MemberAtLine(ATargetLine);
  if ATarget < 0 then
  begin
    AReason := cTexts[TReorderMemberText.NoTarget].Text;
    Exit;
  end;
  AResult.TargetName := ASource.Members[ATarget].Name;
  Result := True;
end;

/// <summary>Deklaration und (wenn verlangt) Rumpf des Mitglieds ASource neben ATarget; False, wenn es schon
/// dort steht oder eine Zeile teilt.</summary>
function Rearrange(ALayout: TClassLayout; const AText: string; ASource, ATarget: Integer;
  const ARequest: TReorderMemberRequest; var AResult: TReorderMemberResult; out AReason: string): Boolean;
var
  mLines: TArray<string>;
  mBreak: string;
  mFirst, mLast, mInsert: Integer;
  mMember: TClassMember;
begin
  Result := False;
  mMember := ALayout.Members[ASource];
  mLines := TTextLines.SplitLines(AText, mBreak);
  mFirst := BlockStart(ALayout, mLines, ASource);
  mLast := mMember.LastLine;
  if ARequest.After then
  begin
    mInsert := ALayout.Members[ATarget].LastLine + 1;
  end
  else
  begin
    mInsert := BlockStart(ALayout, mLines, ATarget);
  end;
  if SharesLine(ALayout, ASource, mFirst, mLast) or SharesLine(ALayout, ATarget, ALayout.Members[ATarget].FirstLine,
    ALayout.Members[ATarget].LastLine) then
  begin
    AReason := cTexts[TReorderMemberText.SharedLine].Fmt([mMember.Name]);
    Exit;
  end;
  if (mInsert >= mFirst) and (mInsert <= mLast + 1) then
  begin
    AReason := cTexts[TReorderMemberText.SameMember].Fmt([mMember.Name]);
    Exit;
  end;
  AResult.NewText := TTextLines.JoinLines(MoveLines(mLines, mFirst, mLast, mInsert), mBreak);
  // Die Deklaration bleibt im Deklarationsteil: Zeilen des Rumpfs verschieben sich dadurch nicht.
  if not ARequest.DeclarationOnly and (mMember.BodyFirstLine >= 0) and
    (ARequest.Options.Placement <> TMethodPlacement.Off) then
  begin
    AResult.NewText := PlaceBody(AResult.NewText, mMember.BodyFirstLine, mMember.BodyLastLine, ARequest.Options,
      AResult.BodyMoved);
  end;
  Result := True;
end;

{ TReorderMember }

class function TReorderMember.Plan(ATree: TSyntaxTree; const AText: string; const ARequest: TReorderMemberRequest;
  out AResult: TReorderMemberResult; out AReason: string): Boolean;
var
  mDecl: TSyntaxNode;
  mLayout: TClassLayout;
  mSource, mTarget: Integer;
begin
  AResult := Default(TReorderMemberResult);
  Result := False;
  AReason := cTexts[TReorderMemberText.NoMember].Text;
  mDecl := TClassLayout.DeclAt(ATree, ARequest.SourceLine, True);
  if mDecl = nil then
  begin
    Exit;
  end;
  mLayout := TClassLayout.Read(ATree, AText, mDecl);
  try
    mSource := mLayout.MemberAtLine(ARequest.SourceLine);
    if mSource < 0 then
    begin
      Exit;
    end;
    AResult.Name := mLayout.Members[mSource].Name;
    if not TargetIn(ATree, AText, mLayout, ARequest.TargetLine, AResult, mTarget, AReason) then
    begin
      // Anderer Typ in der Kette: kein Fehler, das Verschieben übernimmt „Mitglied verschieben“.
      Result := AResult.MoveDirection <> '';
      Exit;
    end;
    AResult.OldVisibility := TClassEdits.VisibilityName(mLayout.Members[mSource].Visibility);
    AResult.NewVisibility := TClassEdits.VisibilityName(mLayout.Members[mTarget].Visibility);
    Result := Rearrange(mLayout, AText, mSource, mTarget, ARequest, AResult, AReason);
  finally
    mLayout.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Editing.Internals.ReorderMember', cTexts);

end.
