// myHtmlRenderer.js
import { LightningElement, api } from 'lwc';

export default class MyHtmlRenderer extends LightningElement {
    @api htmlContent;

    // Helper function to decode HTML entities
    decodeHtml(html) {
        const txt = document.createElement('textarea');
        txt.innerHTML = html;
        return txt.value;
    }

    renderedCallback() {
        const container = this.template.querySelector('.html-content');
        if (container && this.htmlContent) {
            // Decode HTML entities before setting innerHTML
            const decodedHtml = this.decodeHtml(this.htmlContent);
            container.innerHTML = decodedHtml;
        }
    }
}