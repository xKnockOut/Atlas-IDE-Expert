/// <summary>Sammelt sichere Korrekturen für Compilermeldungen über mehrere Dateien (#2631) und fasst sie je Datei ohne
/// Überlappung zusammen.</summary>
/// <remarks>
/// Sichere Korrekturen für Compilermeldungen über mehrere Dateien (#2631): Zu jeder Meldung fragt die Funktion
/// TCompilerExplainer nach der Korrektur (mit derselben Suche nach der verschobenen Zeile wie „Erklären“, #2618).
/// „Sicher“ heißt: genau eine Korrektur ohne Wahl. Die Änderungen einer Datei werden zusammengefasst: Gleiche
/// Änderungen gelten einmal, Einfügungen an derselben Stelle (zwei Units in dieselbe uses-Liste) werden hintereinander
/// gesetzt, überlappende fallen weg (die Meldung bleibt dann für einen zweiten Lauf übrig). Beim Zusammenfassen
/// darf eine Datei keine neuen Syntaxfehler bekommen, sonst wird sie verworfen. Geschrieben wird nichts: Das Ergebnis
/// ist der neue Text je Datei, die Vorschau des Plugins entscheidet.</remarks>
unit Lsp.Internals.CompilerBulkFix;

interface

uses
  System.SysUtils,
  Atlas.Common.Compiler.Explain;

type
  {$SCOPEDENUMS ON}
  /// <summary>Warum eine Meldung nicht korrigiert wird.</summary>
  TCompilerBulkSkip = (
    /// <summary>Keine Korrektur bekannt oder die Voraussetzung an der Stelle fehlt.</summary>
    NoFix,
    /// <summary>Mehrere Korrekturen: der Nutzer muss im Editor wählen.</summary>
    Choice,
    /// <summary>Die Änderung überlappt mit einer anderen der Datei.</summary>
    Overlap,
    /// <summary>Die Datei ist nicht lesbar.</summary>
    Unreadable);
  {$SCOPEDENUMS OFF}

  TCompilerBulkSkipped = record
    Message: TCompilerExplainMessage;
    Reason: TCompilerBulkSkip;
  end;

  /// <summary>Wie oft eine Meldungsnummer in einer Datei korrigiert wird.</summary>
  TCompilerBulkCount = record
    Code: string;
    Count: Integer;
  end;

  TCompilerBulkFile = record
    FileName: string;
    OldText: string;
    /// <summary>Text nach den Korrekturen; gleich OldText, wenn nichts zu ändern ist oder die Datei verworfen wurde.
    /// </summary>
    NewText: string;
    /// <summary>Korrigierte Meldungen.</summary>
    Fixes: Integer;
    /// <summary>Davon an einer verschobenen Zeile (die Datei hat sich seit dem Build geändert).</summary>
    Moved: Integer;
    Counts: TArray<TCompilerBulkCount>;
    /// <summary>Neue Syntaxfehler wären entstanden: verworfen.</summary>
    Rejected: Boolean;
    Diff: string;
    /// <summary>True, wenn die Datei tatsächlich geändert würde: neuer Text weicht ab und wurde nicht wegen neuer
    /// Syntaxfehler verworfen.</summary>
    function Changed: Boolean;
  end;

  TCompilerBulkResult = record
    Files: TArray<TCompilerBulkFile>;
    /// <summary>Meldungen mit sicherer Korrektur (auch die, deren Änderung mit einer anderen überlappt).</summary>
    Safe: TArray<TCompilerExplainMessage>;
    Skipped: TArray<TCompilerBulkSkipped>;
  end;

  TCompilerBulkFix = class
  public
    /// <summary>Korrekturen zu den Meldungen von ARequest (Text, Fixes, Fallen des Projekts wie bei Explain); mit
    /// AScanOnly nur die Liste Safe, ohne Zusammenfassen und Diff.</summary>
    class function Run(const ARequest: TCompilerExplainRequest; AScanOnly: Boolean): TCompilerBulkResult; static;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Documents.TextChanges,
  Atlas.Text.PathKeys;

{ TCompilerBulkFile }

function TCompilerBulkFile.Changed: Boolean;
begin
  Result := (NewText <> OldText) and not Rejected;
end;

type
  /// <summary>Korrektur einer Meldung, ehe die Änderungen der Datei zusammengefasst sind.</summary>
  TCandidate = record
    Message: TCompilerExplainMessage;
    Edits: TArray<TTextEdit>;
    Moved: Boolean;
  end;

  /// <summary>Wie eine Änderung zu den schon angenommenen passt.</summary>
  TEditFit = (Disjoint, Same, Join, Conflict);

function IsInsertion(const AEdit: TTextEdit): Boolean;
begin
  Result := (AEdit.Range.StartPos.Line = AEdit.Range.EndPos.Line) and
    (AEdit.Range.StartPos.Character = AEdit.Range.EndPos.Character);
end;

/// <summary>Die Bereiche haben gemeinsame Zeichen; aneinandergrenzende Bereiche und Einfügungen an derselben Stelle
/// zählen nicht.</summary>
function Overlaps(const ALeft, ARight: TTextRange): Boolean;
begin
  Result := (TTextPosition.Compare(ALeft.StartPos, ARight.EndPos) < 0) and
    (TTextPosition.Compare(ARight.StartPos, ALeft.EndPos) < 0);
end;

function FitOf(const AEdit: TTextEdit; const AAccepted: TList<TTextEdit>; out AIndex: Integer): TEditFit;
var
  mIndex: Integer;
  mOther: TTextEdit;
begin
  Result := TEditFit.Disjoint;
  AIndex := -1;
  for mIndex := 0 to AAccepted.Count - 1 do
  begin
    mOther := AAccepted[mIndex];
    if (TTextPosition.Compare(mOther.Range.StartPos, AEdit.Range.StartPos) = 0) and
      (TTextPosition.Compare(mOther.Range.EndPos, AEdit.Range.EndPos) = 0) then
    begin
      AIndex := mIndex;
      if mOther.NewText = AEdit.NewText then
      begin
        Exit(TEditFit.Same);
      end;
      if IsInsertion(AEdit) then
      begin
        Exit(TEditFit.Join);
      end;
      Exit(TEditFit.Conflict);
    end;
    if Overlaps(mOther.Range, AEdit.Range) then
    begin
      Exit(TEditFit.Conflict);
    end;
  end;
end;

/// <summary>Alle Änderungen von ACandidate passen zu den angenommenen (oder sind schon da).</summary>
function Fits(const ACandidate: TCandidate; const AAccepted: TList<TTextEdit>): Boolean;
var
  mEdit: TTextEdit;
  mIndex: Integer;
begin
  for mEdit in ACandidate.Edits do
  begin
    if FitOf(mEdit, AAccepted, mIndex) = TEditFit.Conflict then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

procedure Accept(const ACandidate: TCandidate; const AAccepted: TList<TTextEdit>);
var
  mEdit, mJoined: TTextEdit;
  mIndex: Integer;
begin
  for mEdit in ACandidate.Edits do
  begin
    case FitOf(mEdit, AAccepted, mIndex) of
      TEditFit.Disjoint:
        AAccepted.Add(mEdit);
      TEditFit.Join:
        begin
          mJoined := AAccepted[mIndex];
          mJoined.NewText := mJoined.NewText + mEdit.NewText;
          AAccepted[mIndex] := mJoined;
        end;
    end;
  end;
end;

procedure CountCode(var ACounts: TArray<TCompilerBulkCount>; const ACode: string);
var
  mIndex: Integer;
  mCount: TCompilerBulkCount;
begin
  for mIndex := 0 to High(ACounts) do
  begin
    if SameText(ACounts[mIndex].Code, ACode) then
    begin
      Inc(ACounts[mIndex].Count);
      Exit;
    end;
  end;
  mCount.Code := ACode;
  mCount.Count := 1;
  ACounts := ACounts + [mCount];
end;

/// <summary>Eine Datei: Änderungen der Kandidaten zusammenfassen, anwenden, auf neue Syntaxfehler prüfen.</summary>
function FileResult(const AFileName, AText: string; const ACandidates: TArray<TCandidate>;
  var ASkipped: TArray<TCompilerBulkSkipped>): TCompilerBulkFile;
var
  mAccepted: TList<TTextEdit>;
  mCandidate: TCandidate;
  mSkipped: TCompilerBulkSkipped;
  mDiagnostic: TSyntaxDiagnostic;
begin
  Result := Default(TCompilerBulkFile);
  Result.FileName := AFileName;
  Result.OldText := AText;
  Result.NewText := AText;
  mAccepted := TList<TTextEdit>.Create;
  try
    for mCandidate in ACandidates do
    begin
      if Fits(mCandidate, mAccepted) then
      begin
        Accept(mCandidate, mAccepted);
        Inc(Result.Fixes);
        CountCode(Result.Counts, mCandidate.Message.Code);
        if mCandidate.Moved then
        begin
          Inc(Result.Moved);
        end;
      end
      else
      begin
        mSkipped.Message := mCandidate.Message;
        mSkipped.Reason := TCompilerBulkSkip.Overlap;
        ASkipped := ASkipped + [mSkipped];
      end;
    end;
    if mAccepted.Count = 0 then
    begin
      Exit;
    end;
    Result.NewText := TTextChanges.Apply(AText, mAccepted.ToArray);
    if TSyntaxTreeCache.MoreErrors(AText, Result.NewText, mDiagnostic) then
    begin
      Result.Rejected := True;
      Result.NewText := AText;
      Exit;
    end;
    Result.Diff := TCompilerExplainer.UnifiedDiff(AFileName, AText, TTextChanges.Diff(AText, Result.NewText));
  finally
    mAccepted.Free;
  end;
end;

{ TCompilerBulkFix }

/// <summary>Anfrage mit nur einer Meldung, sonst wie ARequest; der Text einer Datei wird nur einmal gelesen.</summary>
function SingleRequest(const ARequest: TCompilerExplainRequest; const AMessage: TCompilerExplainMessage;
  const AReadText: TDocumentReadText): TCompilerExplainRequest;
begin
  Result := TCompilerExplainRequest.Create([AMessage], ARequest.Language);
  Result.DelphiVersion := ARequest.DelphiVersion;
  Result.ReadText := AReadText;
  Result.Fixes := ARequest.Fixes;
  Result.ProjectTraps := ARequest.ProjectTraps;
end;

/// <summary>Leser, der jede Datei nur einmal über AInner liest (gleiche Antwort auch bei Fehlschlag); verschieden
/// geschriebene Pfade derselben Datei zählen als eine.</summary>
function CachedReader(const AInner: TDocumentReadText; const ACache: TDictionary<string, string>;
  const AMissing: TList<string>): TDocumentReadText;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    var
      mKey: string;
    begin
      mKey := TPathKeys.KeyOf(AFileName);
      if ACache.TryGetValue(mKey, AText) then
      begin
        Exit(True);
      end;
      Result := Assigned(AInner) and not AMissing.Contains(mKey) and AInner(AFileName, AText);
      if Result then
      begin
        ACache.Add(mKey, AText);
      end
      else
      begin
        AText := '';
        AMissing.Add(mKey);
      end;
    end;
end;

/// <summary>Kandidat zur Meldung AMessage; False mit dem Grund ASkip, wenn sie keine sichere Korrektur hat.</summary>
function CandidateOf(const ARequest: TCompilerExplainRequest; const AMessage: TCompilerExplainMessage;
  const AReadText: TDocumentReadText; const AMissing: TList<string>; out ACandidate: TCandidate;
  out ASkip: TCompilerBulkSkip): Boolean;
var
  mExplanation: TCompilerExplanation;
  mExplanations: TArray<TCompilerExplanation>;
begin
  ACandidate := Default(TCandidate);
  ACandidate.Message := AMessage;
  ASkip := TCompilerBulkSkip.NoFix;
  mExplanations := TCompilerExplainer.Explain(SingleRequest(ARequest, AMessage, AReadText));
  mExplanation := mExplanations[0];
  if AMissing.Contains(TPathKeys.KeyOf(AMessage.FileName)) then
  begin
    ASkip := TCompilerBulkSkip.Unreadable;
    Exit(False);
  end;
  if mExplanation.FixEdits = nil then
  begin
    Exit(False);
  end;
  if mExplanation.FixAlternatives > 1 then
  begin
    ASkip := TCompilerBulkSkip.Choice;
    Exit(False);
  end;
  ACandidate.Edits := mExplanation.FixEdits;
  ACandidate.Moved := mExplanation.LineNow <> 0;
  Result := True;
end;

class function TCompilerBulkFix.Run(const ARequest: TCompilerExplainRequest; AScanOnly: Boolean): TCompilerBulkResult;
var
  mCache: TDictionary<string, string>;
  mMissing: TList<string>;
  mReader: TDocumentReadText;
  mByFile: TDictionary<string, TArray<TCandidate>>;
  mOrder: TList<string>;
  mMessage: TCompilerExplainMessage;
  mCandidate: TCandidate;
  mCandidates: TArray<TCandidate>;
  mSkipped: TCompilerBulkSkipped;
  mSkip: TCompilerBulkSkip;
  mKey, mFileName, mText: string;
begin
  Result := Default(TCompilerBulkResult);
  mCache := TDictionary<string, string>.Create;
  mMissing := TList<string>.Create;
  mByFile := TDictionary<string, TArray<TCandidate>>.Create;
  mOrder := TList<string>.Create;
  try
    mReader := CachedReader(ARequest.ReadText, mCache, mMissing);
    for mMessage in ARequest.Messages do
    begin
      if CandidateOf(ARequest, mMessage, mReader, mMissing, mCandidate, mSkip) then
      begin
        Result.Safe := Result.Safe + [mMessage];
        mKey := TPathKeys.KeyOf(mMessage.FileName);
        if not mByFile.TryGetValue(mKey, mCandidates) then
        begin
          mCandidates := nil;
          mOrder.Add(mMessage.FileName);
        end;
        mByFile.AddOrSetValue(mKey, mCandidates + [mCandidate]);
      end
      else
      begin
        mSkipped.Message := mMessage;
        mSkipped.Reason := mSkip;
        Result.Skipped := Result.Skipped + [mSkipped];
      end;
    end;
    if AScanOnly then
    begin
      Exit;
    end;
    for mFileName in mOrder do
    begin
      mKey := TPathKeys.KeyOf(mFileName);
      mCache.TryGetValue(mKey, mText);
      Result.Files := Result.Files + [FileResult(mFileName, mText, mByFile[mKey], Result.Skipped)];
    end;
  finally
    mOrder.Free;
    mByFile.Free;
    mMissing.Free;
    mCache.Free;
  end;
end;

end.
