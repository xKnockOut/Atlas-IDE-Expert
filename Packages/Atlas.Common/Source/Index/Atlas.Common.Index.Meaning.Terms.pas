/// <summary>Zerlegt Text und Bezeichner in Wörter und Terme für die Suche nach Bedeutung (#2294), mit Stammbildung und
/// Synonymen.</summary>
/// <remarks>
/// Wörter und Terme für die Suche nach Bedeutung (#2294, Stufe 1 ohne KI).
///
/// - Words zerlegt Text und Bezeichner in Wörter: an allem, was kein Buchstabe und keine Ziffer ist, an
///   CamelCase (NachlassAnwenden → nachlass, anwenden; HTTPServer → http, server) und am Wechsel zu Ziffern.
///   Kleinschreibung; Umlaute und ß werden umschrieben (Größe = groesse), damit Bezeichner ohne Umlaute
///   passen.
/// - Stem ist eine leichte Stammbildung für Deutsch und Englisch zugleich: häufige Endungen weg
///   (-ungen, -ung, -heit, -keit, -lich, -isch, -ing, -ed, -et, -ies → -y, -en, -er, -es, -e, -s), bis zu dreimal
///   nacheinander, der Stamm bleibt mindestens drei Zeichen lang. Kein Snowball: genug, damit Plural und Verbformen
///   zusammenfallen
///   (prüfen/prüft/prüfung, load/loads/loading).
/// - Terms = Words ohne Füllwörter (der, die, wo, wird, the, is, of …), dann Stem.
/// - Synonyme: eine kleine eingebaute Liste Deutsch → Englisch für Begriffe aus der Programmierung (laden → load,
///   read; prüfen → check, validate, verify …) und eigene Einträge "rabatt=nachlass,skonto,discount" (Einstellung
///   navigation.meaningSynonyms). Expand liefert zu einem Term seine Synonyme als Terme; die Beziehung gilt in
///   beide Richtungen.</remarks>
unit Atlas.Common.Index.Meaning.Terms;

interface

uses
  System.Generics.Collections;

type
  TMeaningTerms = class
  private
    class var FBuiltIn: TArray<string>;
  public
    /// <summary>Wörter von AText in Kleinschreibung, Umlaute umschrieben, in Reihenfolge (auch doppelte).
    /// </summary>
    class function Words(const AText: string): TArray<string>; static;
    /// <summary>Leichter Stamm eines Worts (schon klein und umschrieben).</summary>
    class function Stem(const AWord: string): string; static;
    /// <summary>Füllwort, das keinen Inhalt trägt?</summary>
    class function IsStopWord(const AWord: string): Boolean; static;
    /// <summary>Terme von AText: Wörter ohne Füllwörter, gestemmt, in Reihenfolge.</summary>
    class function Terms(const AText: string): TArray<string>; static;
    /// <summary>Eingebaute Synonymeinträge im Format "wort=synonym,synonym".</summary>
    class function BuiltInSynonyms: TArray<string>; static;
  end;

  /// <summary>Synonyme als Terme in beiden Richtungen.</summary>
  TMeaningSynonyms = class
  private
    FMap: TObjectDictionary<string, TList<string>>;
    FShown: TDictionary<string, string>;
    /// <summary>Trägt B als Synonym von A ein; leere und gleiche Terme zählen nicht.</summary>
    procedure Link(const A, B: string);
    /// <summary>Merkt zum Term ATerm das erste Wort aus AText, das kein Füllwort ist, zum Anzeigen.</summary>
    procedure Remember(const AText, ATerm: string);
  public
    /// <summary>Ohne Synonyme.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Einträge "wort=synonym,synonym"; Einträge ohne "=" oder ohne Synonym zählen nicht.</summary>
    procedure AddEntries(const AEntries: TArray<string>);
    /// <summary>Synonyme des Terms ATerm als Terme, ohne ATerm selbst, sortiert; nil ohne.</summary>
    function Expand(const ATerm: string): TArray<string>;
    /// <summary>Wort, wie es im Eintrag steht (klein, Umlaute umschrieben), zum Term ATerm; ATerm ohne Eintrag.
    /// </summary>
    function Shown(const ATerm: string): string;
  end;

implementation

uses
  System.SysUtils,
  System.Character;

const
  cStopWords: array[0..80] of string = (
    'der', 'die', 'das', 'den', 'dem', 'des', 'ein', 'eine', 'einen', 'einem', 'einer', 'und', 'oder', 'wo', 'wie',
    'was', 'wer', 'wird', 'werden', 'wurde', 'ist', 'sind', 'im', 'in', 'am', 'an', 'auf', 'aus', 'bei', 'mit', 'von',
    'vom', 'zu', 'zum', 'zur', 'fuer', 'ob', 'es', 'sich', 'nicht', 'dass', 'man', 'hier', 'nach', 'beim', 'vor',
    'ueber', 'unter', 'durch', 'the', 'a', 'an', 'of',
    'to', 'is', 'are', 'be', 'and', 'or', 'for', 'on', 'at', 'by', 'with', 'from', 'where', 'how', 'what', 'which',
    'does', 'do', 'it', 'this', 'that',
    // Marken der XML-Doku.
    'summary', 'param', 'returns', 'remarks', 'cref', 'para', 'seealso');

  // Endungen in Prüfreihenfolge (längste zuerst).
  cSuffixes: array[0..14] of string = ('ungen', 'ung', 'heit', 'keit', 'lich', 'isch', 'ing', 'ies', 'ed', 'et',
    'en', 'er', 'es', 'e', 's');
  // Höchstens so viele Endungen nacheinander (strings → string → str, string → str).
  cMaxStrips = 3;

/// <summary>Umlaute und ß umschreiben, sonst klein.</summary>
function Folded(AChar: Char): string;
begin
  case AChar of
    #$00E4, #$00C4: // ä, Ä
      Result := 'ae';
    #$00F6, #$00D6: // ö, Ö
      Result := 'oe';
    #$00FC, #$00DC: // ü, Ü
      Result := 'ue';
    #$00DF: // ß
      Result := 'ss';
  else
    Result := AChar.ToLower;
  end;
end;

/// <summary>Beginnt an AIndex ein neues Wort innerhalb eines Bezeichners (CamelCase, Ziffern)?</summary>
function IsBreak(const AText: string; AIndex: Integer): Boolean;
var
  mPrev, mChar: Char;
begin
  mPrev := AText[AIndex - 1];
  mChar := AText[AIndex];
  Result := (mChar.IsUpper and mPrev.IsLower) or (mChar.IsDigit <> mPrev.IsDigit) or
    // HTTPServer: das S vor "erver" beginnt ein neues Wort.
    (mChar.IsUpper and mPrev.IsUpper and (AIndex < Length(AText)) and AText[AIndex + 1].IsLower);
end;

class function TMeaningTerms.Words(const AText: string): TArray<string>;
var
  mIndex, mCount: Integer;
  mWord: string;
  mChar: Char;

  procedure Flush;
  begin
    if mWord <> '' then
    begin
      if mCount = Length(Result) then
      begin
        SetLength(Result, 2 * mCount + 8);
      end;
      Result[mCount] := mWord;
      Inc(mCount);
      mWord := '';
    end;
  end;

begin
  Result := nil;
  mCount := 0;
  mWord := '';
  for mIndex := 1 to Length(AText) do
  begin
    mChar := AText[mIndex];
    if not mChar.IsLetterOrDigit then
    begin
      Flush;
      Continue;
    end;
    if (mWord <> '') and IsBreak(AText, mIndex) then
    begin
      Flush;
    end;
    mWord := mWord + Folded(mChar);
  end;
  Flush;
  SetLength(Result, mCount);
end;

/// <summary>Eine Endung von AWord abnehmen; False ohne passende Endung. „s“ nach „s“ bleibt (class, process).
/// </summary>
function StripSuffix(var AWord: string): Boolean;
var
  mSuffix: string;
begin
  for mSuffix in cSuffixes do
  begin
    if (Length(AWord) - Length(mSuffix) >= 3) and AWord.EndsWith(mSuffix) and
      not ((mSuffix = 's') and AWord.EndsWith('ss')) then
    begin
      AWord := Copy(AWord, 1, Length(AWord) - Length(mSuffix));
      if mSuffix = 'ies' then
      begin
        AWord := AWord + 'y';
      end;
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TMeaningTerms.Stem(const AWord: string): string;
var
  mStep: Integer;
begin
  Result := AWord;
  for mStep := 1 to cMaxStrips do
  begin
    if not StripSuffix(Result) then
    begin
      Break;
    end;
  end;
end;

class function TMeaningTerms.IsStopWord(const AWord: string): Boolean;
var
  mStop: string;
begin
  for mStop in cStopWords do
  begin
    if mStop = AWord then
    begin
      Exit(True);
    end;
  end;
  Result := (Length(AWord) < 2);
end;

class function TMeaningTerms.Terms(const AText: string): TArray<string>;
var
  mWord: string;
  mCount: Integer;
begin
  Result := nil;
  mCount := 0;
  for mWord in Words(AText) do
  begin
    if IsStopWord(mWord) then
    begin
      Continue;
    end;
    SetLength(Result, mCount + 1);
    Result[mCount] := Stem(mWord);
    Inc(mCount);
  end;
end;

class function TMeaningTerms.BuiltInSynonyms: TArray<string>;
begin
  if FBuiltIn = nil then
  begin
    FBuiltIn := TArray<string>.Create(
      'laden=load,read,open', 'speichern=save,store,write,persist', 'schreiben=write,save', 'lesen=read,parse',
      'loeschen=delete,remove,clear', 'entfernen=remove,delete', 'suchen=search,find,lookup', 'finden=find,search',
      'pruefen=check,validate,verify,test', 'pruefung=check,validation', 'fehler=error,exception,fault,failure',
      'warnung=warning', 'hinweis=hint,note', 'datei=file', 'ordner=folder,directory', 'pfad=path',
      'einstellung=setting,option,config,configuration', 'zeile=line', 'spalte=column', 'zeichen=char,character',
      'text=text,string', 'zahl=number,count', 'anzahl=count,number', 'liste=list', 'tabelle=table,grid',
      'fenster=window,form,dialog', 'knopf=button', 'menue=menu', 'leiste=bar,toolbar', 'eintrag=entry,item',
      'auswahl=selection,select', 'markierung=selection,mark', 'aendern=change,modify,update,edit',
      'aktualisieren=update,refresh', 'zeichnen=paint,draw,render', 'anzeigen=show,display,view',
      'verbergen=hide', 'oeffnen=open', 'schliessen=close', 'starten=start,run,launch', 'beenden=stop,quit,exit',
      'abbrechen=cancel,abort', 'warten=wait', 'zeit=time,timer', 'datum=date', 'benutzer=user', 'kunde=customer',
      'rechnung=invoice', 'auftrag=order', 'preis=price', 'betrag=amount,sum', 'summe=sum,total',
      'rabatt=discount', 'steuer=tax', 'speicher=memory', 'leck=leak', 'freigeben=free,release,dispose',
      'erzeugen=create,new,build', 'umbenennen=rename', 'verschieben=move', 'kopieren=copy', 'einfuegen=insert,paste',
      'sortieren=sort,order', 'vergleichen=compare', 'formatieren=format', 'uebersetzen=compile,translate',
      'bauen=build,compile', 'protokoll=log,logger', 'haltepunkt=breakpoint', 'aufruf=call', 'ereignis=event',
      'klasse=class', 'methode=method', 'routine=routine,procedure,function', 'schnittstelle=interface',
      'vererbung=inheritance,ancestor', 'eigenschaft=property', 'feld=field', 'wert=value', 'typ=type',
      'regel=rule', 'befund=finding,issue,diagnostic', 'vorschlag=suggestion,proposal', 'vervollstaendigung=completion',
      'lesezeichen=bookmark', 'verlauf=history', 'aenderung=change', 'herunterladen=download',
      'hochladen=upload', 'verbindung=connection', 'netz=network', 'anfrage=request', 'antwort=response,reply',
      'nachricht=message', 'thread=thread', 'hauptthread=mainthread', 'einreihen=queue,enqueue',
      'neuzeichnen=repaint,invalidate,refresh', 'sprache=language,locale', 'uebersetzung=translation',
      'pruefsumme=checksum,hash', 'version=version', 'vertrag=contract', 'modul=module,package');
  end;
  Result := FBuiltIn;
end;

{ TMeaningSynonyms }

constructor TMeaningSynonyms.Create;
begin
  inherited Create;
  FMap := TObjectDictionary<string, TList<string>>.Create([doOwnsValues]);
  FShown := TDictionary<string, string>.Create;
end;

destructor TMeaningSynonyms.Destroy;
begin
  FShown.Free;
  FMap.Free;
  inherited Destroy;
end;

procedure TMeaningSynonyms.Link(const A, B: string);
var
  mList: TList<string>;
begin
  if (A = '') or (B = '') or (A = B) then
  begin
    Exit;
  end;
  if not FMap.TryGetValue(A, mList) then
  begin
    mList := TList<string>.Create;
    FMap.Add(A, mList);
  end;
  if not mList.Contains(B) then
  begin
    mList.Add(B);
  end;
end;

/// <summary>Erster Term von AText ('' ohne).</summary>
function FirstTerm(const AText: string): string;
var
  mTerms: TArray<string>;
begin
  mTerms := TMeaningTerms.Terms(AText);
  Result := '';
  if Length(mTerms) > 0 then
  begin
    Result := mTerms[0];
  end;
end;

procedure TMeaningSynonyms.AddEntries(const AEntries: TArray<string>);
var
  mEntry, mOther, mHead, mTerm: string;
  mAt: Integer;
begin
  for mEntry in AEntries do
  begin
    mAt := Pos('=', mEntry);
    if mAt = 0 then
    begin
      Continue;
    end;
    mHead := FirstTerm(Copy(mEntry, 1, mAt - 1));
    Remember(Copy(mEntry, 1, mAt - 1), mHead);
    for mOther in Copy(mEntry, mAt + 1, MaxInt).Split([',']) do
    begin
      mTerm := FirstTerm(mOther);
      Remember(mOther, mTerm);
      Link(mHead, mTerm);
      Link(mTerm, mHead);
    end;
  end;
end;

procedure TMeaningSynonyms.Remember(const AText, ATerm: string);
var
  mWord: string;
begin
  if (ATerm = '') or FShown.ContainsKey(ATerm) then
  begin
    Exit;
  end;
  for mWord in TMeaningTerms.Words(AText) do
  begin
    if not TMeaningTerms.IsStopWord(mWord) then
    begin
      FShown.Add(ATerm, mWord);
      Exit;
    end;
  end;
end;

function TMeaningSynonyms.Shown(const ATerm: string): string;
begin
  if not FShown.TryGetValue(ATerm, Result) then
  begin
    Result := ATerm;
  end;
end;

function TMeaningSynonyms.Expand(const ATerm: string): TArray<string>;
var
  mList: TList<string>;
begin
  Result := nil;
  if FMap.TryGetValue(ATerm, mList) then
  begin
    Result := mList.ToArray;
    TArray.Sort<string>(Result);
  end;
end;

end.
