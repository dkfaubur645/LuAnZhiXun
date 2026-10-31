package com.luan.service;

import com.luan.common.BizException;
import org.apache.pdfbox.Loader;
import org.apache.pdfbox.text.PDFTextStripper;
import org.springframework.stereotype.Component;

import java.io.ByteArrayInputStream;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import java.util.zip.ZipEntry;
import java.util.zip.ZipInputStream;

@Component
public class KnowledgeDocumentParser {

    private static final Pattern SECTION = Pattern.compile("^##\\s+(.+?)\\s*$", Pattern.MULTILINE);
    private static final Pattern KEYWORDS = Pattern.compile("^keywords:\\s*(.+?)\\s*$",
            Pattern.MULTILINE | Pattern.CASE_INSENSITIVE);
    private static final Pattern DOCX_TEXT = Pattern.compile("<w:t[^>]*>(.*?)</w:t>",
            Pattern.DOTALL);
    private static final int MAX_CHUNK_CHARS = 900;
    private static final int CHUNK_OVERLAP = 100;

    public record ParsedChunk(String title, List<String> keywords, String content) {}

    public String extension(String filename) {
        if (filename == null || !filename.contains(".")) return "";
        return filename.substring(filename.lastIndexOf('.') + 1).toLowerCase(Locale.ROOT);
    }

    public String extract(String filename, byte[] data) {
        String ext = extension(filename);
        try {
            return switch (ext) {
                case "md", "markdown", "txt" -> new String(data, StandardCharsets.UTF_8);
                case "pdf" -> {
                    try (var document = Loader.loadPDF(data)) {
                        yield new PDFTextStripper().getText(document);
                    }
                }
                case "docx" -> extractDocx(data);
                default -> throw new BizException("知识文档仅支持 md / txt / pdf / docx");
            };
        } catch (BizException e) {
            throw e;
        } catch (Exception e) {
            throw new BizException("知识文档解析失败: " + e.getMessage());
        }
    }

    public List<ParsedChunk> parse(String documentTitle, String raw) {
        String normalized = raw == null ? "" : raw.replace("\r\n", "\n").replace('\r', '\n').trim();
        if (normalized.isEmpty()) throw new BizException("知识文档内容为空");
        List<ParsedChunk> chunks = new ArrayList<>();
        Matcher matcher = SECTION.matcher(normalized);
        List<int[]> spans = new ArrayList<>();
        List<String> titles = new ArrayList<>();
        while (matcher.find()) {
            spans.add(new int[]{matcher.start(), matcher.end()});
            titles.add(matcher.group(1).trim());
        }
        if (spans.isEmpty()) {
            addSections(chunks, documentTitle, List.of(), normalized);
        } else {
            for (int i = 0; i < spans.size(); i++) {
                int from = spans.get(i)[1];
                int to = i + 1 < spans.size() ? spans.get(i + 1)[0] : normalized.length();
                String body = normalized.substring(from, to).trim();
                addSections(chunks, documentTitle + " / " + titles.get(i), List.of(), body);
            }
        }
        return chunks;
    }

    private void addSections(List<ParsedChunk> out, String title, List<String> inheritedKeywords, String body) {
        List<String> keywords = new ArrayList<>(inheritedKeywords);
        Matcher km = KEYWORDS.matcher(body);
        if (km.find()) {
            for (String word : km.group(1).split("[,，]")) {
                if (!word.isBlank()) keywords.add(word.trim());
            }
            body = (body.substring(0, km.start()) + body.substring(km.end())).trim();
        }
        if (body.length() <= MAX_CHUNK_CHARS) {
            out.add(new ParsedChunk(title, keywords, body));
            return;
        }
        String[] paragraphs = body.split("\\n\\s*\\n");
        StringBuilder part = new StringBuilder();
        int index = 1;
        for (String paragraph : paragraphs) {
            if (part.length() > 0 && part.length() + paragraph.length() > MAX_CHUNK_CHARS) {
                out.add(new ParsedChunk(title + " / " + index++, keywords, part.toString().trim()));
                String previous = part.toString();
                part.setLength(0);
                if (previous.length() > CHUNK_OVERLAP) {
                    part.append(previous.substring(previous.length() - CHUNK_OVERLAP)).append('\n');
                }
            }
            part.append(paragraph).append("\n\n");
        }
        if (!part.toString().isBlank())
            out.add(new ParsedChunk(title + " / " + index, keywords, part.toString().trim()));
    }

    private String extractDocx(byte[] data) throws Exception {
        StringBuilder text = new StringBuilder();
        try (ZipInputStream zip = new ZipInputStream(new ByteArrayInputStream(data))) {
            ZipEntry entry;
            while ((entry = zip.getNextEntry()) != null) {
                if (!"word/document.xml".equals(entry.getName())) continue;
                String xml = new String(zip.readAllBytes(), StandardCharsets.UTF_8);
                Matcher matcher = DOCX_TEXT.matcher(xml);
                while (matcher.find()) {
                    text.append(unescapeXml(matcher.group(1))).append(' ');
                }
                text.append('\n');
            }
        }
        return text.toString();
    }

    private String unescapeXml(String value) {
        return value.replace("&lt;", "<").replace("&gt;", ">")
                .replace("&quot;", "\"").replace("&apos;", "'").replace("&amp;", "&");
    }
}
