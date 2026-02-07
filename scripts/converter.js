#!/usr/bin/env node

/**
 * MediaWiki内容转换器
 * 支持Markdown到MediaWiki格式转换，模板渲染等功能
 */

const fs = require('fs');
const path = require('path');
const mustache = require('mustache');

// 模板目录
const TEMPLATE_DIR = path.join(__dirname, '../config/templates');

// 加载模板
function loadTemplate(templateName) {
    const templatePath = path.join(TEMPLATE_DIR, `${templateName}.mustache`);
    
    try {
        return fs.readFileSync(templatePath, 'utf8');
    } catch (error) {
        throw new Error(`无法加载模板: ${templateName}, 路径: ${templatePath}, 错误: ${error.message}`);
    }
}

// 应用模板
function applyTemplate(templateName, data) {
    const template = loadTemplate(templateName);
    return mustache.render(template, data);
}

// Markdown到MediaWiki格式转换
function markdownToWikitext(markdown) {
    let wikitext = markdown;
    
    // 标题转换
    wikitext = wikitext.replace(/^# (.*$)/gm, '== $1 ==');
    wikitext = wikitext.replace(/^## (.*$)/gm, '=== $1 ===');
    wikitext = wikitext.replace(/^### (.*$)/gm, '==== $1 ====');
    wikitext = wikitext.replace(/^#### (.*$)/gm, '===== $1 =====');
    
    // 粗体
    wikitext = wikitext.replace(/\*\*(.*?)\*\*/g, "'''$1'''");
    
    // 斜体
    wikitext = wikitext.replace(/\*(.*?)\*/g, "''$1''");
    
    // 无序列表
    wikitext = wikitext.replace(/^[\t ]*[-*] (.*$)/gm, '* $1');
    
    // 有序列表
    wikitext = wikitext.replace(/^[\t ]*\d+\. (.*$)/gm, '# $1');
    
    // 链接 [text](url) -> [[url|text]] 或 [url text]
    wikitext = wikitext.replace(/\[([^\]]+)\]\(([^)]+)\)/g, function(match, text, url) {
        // 如果是内部链接（不含://）
        if (!url.includes('://')) {
            return `[[${url}|${text}]]`;
        }
        return `[${url} ${text}]`;
    });
    
    // 代码块
    wikitext = wikitext.replace(/```(\w+)?\n([\s\S]*?)\n```/g, '<syntaxhighlight lang="$1">\n$2\n</syntaxhighlight>');
    wikitext = wikitext.replace(/`([^`]+)`/g, '<code>$1</code>');
    
    // 引用块
    wikitext = wikitext.replace(/^> (.*$)/gm, '<blockquote>$1</blockquote>');
    
    // 水平线
    wikitext = wikitext.replace(/^---$/gm, '----');
    
    return wikitext;
}

// 医案数据转换
function medicalCaseToWikitext(caseData) {
    // 确保必要字段存在
    const requiredFields = ['patient', 'chief_complaint', 'symptoms', 'prescription', 'effect'];
    for (const field of requiredFields) {
        if (!caseData[field]) {
            throw new Error(`医案数据缺少必要字段: ${field}`);
        }
    }
    
    // 合并分类：确保包含默认分类，去重
    const defaultCategories = ['中医医案'];
    let userCategories = caseData.categories || [];
    if (!Array.isArray(userCategories)) {
        userCategories = [userCategories];
    }
    const allCategories = [...new Set([...defaultCategories, ...userCategories])];
    
    // 准备模板数据
    const templateData = {
        ...caseData,
        template_start: "{{医案信息",
        date: caseData.date || new Date().toISOString().split('T')[0],
        categories: allCategories
    };
    
    // 如果是症状数组，转换为<br/>分隔的字符串（最后一个不加<br/>）
    if (Array.isArray(templateData.symptoms)) {
        templateData.symptoms = templateData.symptoms.join('<br/>');
    }
    
    // 对文本字段应用markdown转换（处理换行符和格式）
    const textFields = ['clinical_manifestation', 'pathogenesis_analysis', 'yuan_movement_pathogenesis',
                       'treatment_principle', 'prescription_detail', 'effect_observation', 'notes'];
    
    for (const field of textFields) {
        if (templateData[field] && typeof templateData[field] === 'string') {
            templateData[field] = markdownToWikitext(templateData[field]);
        }
    }
    
    return applyTemplate('medical_case', templateData);
}

// 方剂数据转换
function prescriptionToWikitext(prescriptionData) {
    const requiredFields = ['name', 'composition', 'efficacy', 'indications'];
    for (const field of requiredFields) {
        if (!prescriptionData[field]) {
            throw new Error(`方剂数据缺少必要字段: ${field}`);
        }
    }
    
    // 合并分类：确保包含默认分类，去重
    const defaultCategories = ['方剂'];
    let userCategories = prescriptionData.categories || [];
    if (!Array.isArray(userCategories)) {
        userCategories = [userCategories];
    }
    const allCategories = [...new Set([...defaultCategories, ...userCategories])];
    
    const templateData = {
        ...prescriptionData,
        template_start: "{{方剂信息",
        categories: allCategories
    };
    
    // 对文本字段应用markdown转换（处理换行符和格式）
    const textFields = ['formula_analysis', 'yuan_movement_analysis', 'clinical_application', 'modifications', 
                       'modern_studies', 'usage', 'indications', 'composition', 
                       'efficacy', 'contraindications', 'modern_research'];
    
    for (const field of textFields) {
        if (templateData[field] && typeof templateData[field] === 'string') {
            templateData[field] = markdownToWikitext(templateData[field]);
        }
    }
    
    return applyTemplate('prescription', templateData);
}

// 理论数据转换
function theoryToWikitext(theoryData) {
    const requiredFields = ['name', 'core_concepts'];
    for (const field of requiredFields) {
        if (!theoryData[field]) {
            throw new Error(`理论数据缺少必要字段: ${field}`);
        }
    }
    
    // 合并分类：确保包含默认分类，去重
    const defaultCategories = ['中医理论'];
    let userCategories = theoryData.categories || [];
    if (!Array.isArray(userCategories)) {
        userCategories = [userCategories];
    }
    const allCategories = [...new Set([...defaultCategories, ...userCategories])];
    
    const templateData = {
        ...theoryData,
        template_start: "{{理论信息",
        categories: allCategories
    };
    
    // 对文本字段应用markdown转换（处理换行符和格式）
    const textFields = ['basic_concepts', 'theoretical_system', 'clinical_applications', 
                       'modern_development', 'related_theories', 'core_concepts', 'application_domains'];
    
    for (const field of textFields) {
        if (templateData[field] && typeof templateData[field] === 'string') {
            templateData[field] = markdownToWikitext(templateData[field]);
        }
    }
    
    return applyTemplate('theory', templateData);
}

// 命令行接口
if (require.main === module) {
    const command = process.argv[2];
    
    switch (command) {
        case 'markdown':
            if (process.argv.length < 4) {
                console.error('用法: node converter.js markdown <markdown文件>');
                process.exit(1);
            }
            const markdown = fs.readFileSync(process.argv[3], 'utf8');
            console.log(markdownToWikitext(markdown));
            break;
            
        case 'medical_case':
            if (process.argv.length < 4) {
                console.error('用法: node converter.js medical_case <json文件>');
                process.exit(1);
            }
            const caseData = JSON.parse(fs.readFileSync(process.argv[3], 'utf8'));
            console.log(medicalCaseToWikitext(caseData));
            break;
            
        case 'prescription':
            if (process.argv.length < 4) {
                console.error('用法: node converter.js prescription <json文件>');
                process.exit(1);
            }
            const prescriptionData = JSON.parse(fs.readFileSync(process.argv[3], 'utf8'));
            console.log(prescriptionToWikitext(prescriptionData));
            break;
            
        case 'theory':
            if (process.argv.length < 4) {
                console.error('用法: node converter.js theory <json文件>');
                process.exit(1);
            }
            const theoryData = JSON.parse(fs.readFileSync(process.argv[3], 'utf8'));
            console.log(theoryToWikitext(theoryData));
            break;
            
        default:
            console.log('MediaWiki内容转换器');
            console.log('用法: node converter.js <命令> [参数]');
            console.log('');
            console.log('命令:');
            console.log('  markdown <文件>      Markdown转MediaWiki格式');
            console.log('  medical_case <文件>  医案数据转MediaWiki格式');
            console.log('  prescription <文件>  方剂数据转MediaWiki格式');
            console.log('  theory <文件>        理论数据转MediaWiki格式');
            process.exit(1);
    }
}

module.exports = {
    markdownToWikitext,
    medicalCaseToWikitext,
    prescriptionToWikitext,
    theoryToWikitext,
    applyTemplate
};